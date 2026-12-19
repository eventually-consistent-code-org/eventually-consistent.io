#!/usr/bin/env python

"""
Purpose: Prove the machine-readable side of the site survived. Reads a built
site and checks the feeds, the search index, the sitemap, both LLM exports
and the structured data on every page: each one exists, parses, points only
at pages that were built, and says nothing the site does not offer.
Author(s): John Reed
"""


# Imports
import argparse
import json
import logging
import pathlib
import re
import sys
import urllib.error
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET
from html.parser import HTMLParser
from types import MappingProxyType


# Constants
SITE = "https://eventually-consistent.io"
# Every output a reader's tools fetch, and what a host should call it.
# The content types are the families a feed reader or a crawler accepts.
ENDPOINTS = MappingProxyType({
    "index.xml": ("application/rss+xml", "application/xml", "text/xml"),
    "posts/index.xml": ("application/rss+xml", "application/xml", "text/xml"),
    "index.json": ("application/json",),
    "sitemap.xml": ("application/xml", "text/xml"),
    "llms.txt": ("text/plain",),
    "llms-full.txt": ("text/plain",),
    "robots.txt": ("text/plain",),
})
# The structured data each kind of page is allowed to announce. A page may
# always carry a BreadcrumbList beside these.
ALLOWED_TYPES = MappingProxyType({
    "home": ("WebSite", "Person"),
    "post": ("BlogPosting", "TechArticle", "Article"),
    "product": ("SoftwareSourceCode", "WebPage", "TechArticle"),
    "about": ("ProfilePage",),
    "page": ("WebPage",),
    "list": (),
})
# How each kind reads in a sentence.
KIND_LABELS = MappingProxyType({
    "home": "the home page",
    "post": "an article",
    "product": "a product page",
    "about": "the about page",
    "page": "a plain page",
    "list": "a list page",
})
# The kinds that have to announce something; a list page may stay quiet.
REQUIRED_KINDS = ("home", "post", "product", "about")
# What an article has to say about itself to be worth announcing.
POST_FIELDS = ("headline", "datePublished", "author", "url")
# The site sells nothing and collects no reviews, so none of these may
# appear in structured data, at any depth.
BANNED_KEYS = (
    "aggregateRating", "review", "reviews", "ratingValue", "ratingCount",
    "reviewCount", "offers", "price", "priceCurrency", "priceRange",
)
# Pages that are tools for finding things, not things to be found.
NOT_IN_SEARCH = ("/search/", "/archives/")
EXIT_OK = 0
EXIT_WRONG = 1
EXIT_USAGE = 2


# Log generator
logging.basicConfig(format="%(asctime)s - %(levelname)s - %(name)s - %(message)s")
LOG = logging.getLogger("root.check_outputs")
LOG.setLevel(logging.INFO)


class PageReader(HTMLParser):
    """
    Pulls three things out of one built page: its structured data blocks,
    its canonical address, and whether it is only a redirect.
    """

    def __init__(self):
        """Start with nothing collected."""
        super().__init__(convert_charrefs=True)
        self.in_jsonld = False
        self.blocks = []
        self.canonical = None
        self.is_redirect = False

    def handle_starttag(self, tag, attrs):
        """Notice JSON-LD scripts, the canonical link and a meta refresh."""
        attrs = dict(attrs)
        if tag == "script" and attrs.get("type") == "application/ld+json":
            self.in_jsonld = True
            self.blocks.append("")
        elif tag == "link" and attrs.get("rel") == "canonical":
            self.canonical = attrs.get("href")
        elif tag == "meta" and (attrs.get("http-equiv") or "").lower() == "refresh":
            self.is_redirect = True

    def handle_endtag(self, tag):
        """A closing script tag ends the JSON-LD block."""
        if tag == "script":
            self.in_jsonld = False

    def handle_data(self, data):
        """Collect the text of the JSON-LD block we are inside."""
        if self.in_jsonld:
            self.blocks[-1] += data


class Report:
    """Counts what was looked at and remembers every line that was wrong."""

    def __init__(self):
        """Start with nothing checked."""
        self.checked = 0
        self.wrong = []

    def ok(self, count=1):
        """Record things that were looked at and held."""
        self.checked += count

    def bad(self, where, why):
        """Record one thing that is wrong, and say so right away."""
        self.checked += 1
        self.wrong.append((where, why))
        print(f"WRONG  {where}: {why}")


def site_path(address):
    """
    Turn an address from an output into a path on this site.

    :param address: an absolute or root-relative address
    :returns: the path ("/posts/x/"), or None when it points somewhere else
    """
    parts = urllib.parse.urlsplit(address)
    if parts.scheme or parts.netloc:
        if f"{parts.scheme}://{parts.netloc}" != SITE:
            return None
    return parts.path or "/"


def read_pages(build_dir):
    """
    Read every HTML page in the build.

    :param build_dir: the folder hugo wrote
    :returns: {path: PageReader} for real pages, and the set of redirect paths
    """
    pages = {}
    redirects = set()
    for html_file in sorted(build_dir.rglob("*.html")):
        rel = "/" + html_file.relative_to(build_dir).as_posix()
        path = rel[:-len("index.html")] if rel.endswith("/index.html") else rel
        reader = PageReader()
        with open(html_file, encoding="utf-8") as handle:
            reader.feed(handle.read())
        if reader.is_redirect:
            redirects.add(path)
        else:
            pages[path] = reader
    return pages, redirects


def kind_of(path):
    """
    Say what kind of page lives at a path, which decides the structured
    data it may carry.

    :param path: a path on this site
    :returns: one of the keys of ALLOWED_TYPES
    """
    parts = [part for part in path.split("/") if part]
    kind = "list"
    if not parts:
        kind = "home"
    elif parts == ["about"]:
        kind = "about"
    elif len(parts) == 1 and parts[0] in ("search", "archives", "privacy"):
        kind = "page"
    elif len(parts) == 2 and parts[0] == "posts":
        kind = "post"
    elif len(parts) == 2 and parts[0] == "products":
        kind = "product"
    return kind


def find_banned(node, trail=""):
    """
    Walk a parsed JSON-LD value looking for keys the site may not use.

    :param node: a dict, list or leaf from json.loads
    :param trail: where we are, for the message
    :returns: a list of the banned keys found, with their trail
    """
    found = []
    if isinstance(node, dict):
        for key, value in node.items():
            here = f"{trail}.{key}" if trail else key
            if key in BANNED_KEYS:
                found.append(here)
            found.extend(find_banned(value, here))
    elif isinstance(node, list):
        for item in node:
            found.extend(find_banned(item, trail))
    return found


def entities(block):
    """
    The top-level things one JSON-LD block announces.

    :param block: the parsed block
    :returns: a list of dicts, one per entity
    """
    if isinstance(block, dict) and "@graph" in block:
        return [item for item in block["@graph"] if isinstance(item, dict)]
    if isinstance(block, list):
        return [item for item in block if isinstance(item, dict)]
    return [block] if isinstance(block, dict) else []


def read_entities(path, reader, report):
    """
    Parse one page's JSON-LD blocks and refuse a rating or a price.

    :param path: the page's path
    :param reader: its PageReader
    :param report: the Report to write to
    :returns: the entities the page announces
    """
    announced = []
    for text in reader.blocks:
        try:
            block = json.loads(text)
        except json.JSONDecodeError as error:
            report.bad(path, f"structured data does not parse: {error.msg}")
            continue
        for banned in find_banned(block):
            report.bad(path, f"structured data carries {banned}")
        announced.extend(entities(block))
    return announced


def check_types(path, announced, report):
    """
    What a page announces fits the kind of page it is.

    :param path: the page's path
    :param announced: the entities on the page
    :param report: the Report to write to
    """
    kind = kind_of(path)
    label = KIND_LABELS[kind]
    named = [item.get("@type") for item in announced
             if item.get("@type") != "BreadcrumbList"]
    for name in named:
        if name not in ALLOWED_TYPES[kind]:
            report.bad(path, f"{label} announces itself as {name}")
        else:
            report.ok()
    if kind in REQUIRED_KINDS and not named:
        report.bad(path, f"{label} with no structured data")
    if kind == "post":
        check_post_entity(path, announced, report)
    # A page that says it is source code says where the code is. That is
    # what keeps the type off a product whose repository is private.
    for item in announced:
        if item.get("@type") == "SoftwareSourceCode":
            if not str(item.get("codeRepository", "")).startswith("https://"):
                report.bad(path, "announced as source code with no repository address")
            else:
                report.ok()


def check_structured_data(pages, report):
    """
    Every page's JSON-LD parses, fits the kind of page it is on, points at
    the page it is on, and carries no rating or price.

    :param pages: {path: PageReader}
    :param report: the Report to write to
    :returns: how many JSON-LD blocks were read
    """
    blocks_read = 0
    for path, reader in sorted(pages.items()):
        if path == "/404.html":
            continue
        if reader.canonical is None:
            report.bad(path, "no canonical address")
        elif site_path(reader.canonical) != path:
            report.bad(path, f"canonical address is {reader.canonical}")
        else:
            report.ok()
        blocks_read += len(reader.blocks)
        check_types(path, read_entities(path, reader, report), report)
    return blocks_read


def check_post_entity(path, announced, report):
    """
    An article says its headline, its date, its author and its own address.

    :param path: the post's path
    :param announced: the entities on the page
    :param report: the Report to write to
    """
    articles = [item for item in announced if item.get("@type") in ALLOWED_TYPES["post"]]
    if len(articles) != 1:
        report.bad(path, f"{len(articles)} article entities, expected 1")
        return
    article = articles[0]
    for field in POST_FIELDS:
        if not article.get(field):
            report.bad(path, f"the article is missing {field}")
        else:
            report.ok()
    if article.get("url") and site_path(article["url"]) != path:
        report.bad(path, f"the article says it lives at {article['url']}")


def parse_xml(xml_file):
    """
    Parse a feed or a sitemap from the build. Hugo never writes a document
    type or an entity into either, so one that has them is not ours and is
    refused before the parser sees it (that is where entity tricks live).

    :param xml_file: the file to read
    :returns: the root element
    """
    with open(xml_file, encoding="utf-8") as handle:
        text = handle.read()
    if "<!DOCTYPE" in text or "<!ENTITY" in text:
        raise ValueError("carries a document type or an entity")
    return ET.fromstring(text)


def must_be_built(addresses, pages, report, where):
    """
    Every address an output names is a page in this build. This is what
    keeps a draft, a private page or a dead link out of the feeds.

    :param addresses: the addresses the output names
    :param pages: {path: PageReader}
    :param report: the Report to write to
    :param where: the output's name, for the message
    :returns: the set of paths the output names
    """
    named = set()
    for address in addresses:
        path = site_path(address)
        if path is None:
            report.bad(where, f"names an address that is not this site: {address}")
        elif path not in pages:
            report.bad(where, f"names {path}, which is not a page in this build")
        else:
            report.ok()
            named.add(path)
    return named


def must_cover(named, wanted, report, where, what):
    """
    Every page that should be in an output is in it.

    :param named: the paths the output names
    :param wanted: the paths that have to be there
    :param report: the Report to write to
    :param where: the output's name
    :param what: the word for the pages ("post", "product")
    """
    for path in sorted(wanted - named):
        report.bad(where, f"is missing the {what} {path}")
    report.ok(len(wanted & named))


def check_feed(build_dir, name, pages, report):
    """
    A feed parses as RSS, has items, and each item is a built page with a
    title and a date.

    :returns: the set of paths the feed names
    """
    try:
        root = parse_xml(build_dir / name)
    except (ET.ParseError, ValueError, OSError) as error:
        report.bad(name, f"does not parse as XML: {error}")
        return set()
    items = root.findall("./channel/item")
    if root.tag != "rss" or not items:
        report.bad(name, f"is not an RSS feed with items (root {root.tag}, {len(items)} items)")
        return set()
    links = []
    for item in items:
        link = (item.findtext("link") or "").strip()
        if not (item.findtext("title") or "").strip() or not item.findtext("pubDate"):
            report.bad(name, f"an item has no title or no date ({link or 'no link'})")
        links.append(link)
    return must_be_built(links, pages, report, name)


def check_search_index(build_dir, pages, report):
    """
    The search index parses, every entry has what the search page reads,
    and every entry is a built page.

    :returns: the set of paths the index names
    """
    name = "index.json"
    try:
        with open(build_dir / name, encoding="utf-8") as handle:
            entries = json.load(handle)
    except (json.JSONDecodeError, OSError) as error:
        report.bad(name, f"does not parse as JSON: {error}")
        return set()
    if not isinstance(entries, list) or not entries:
        report.bad(name, "is not a list with entries")
        return set()
    links = []
    for entry in entries:
        if not isinstance(entry, dict) or not entry.get("title") or not entry.get("permalink"):
            report.bad(name, "an entry has no title or no permalink")
            continue
        if "content" not in entry or "summary" not in entry:
            report.bad(name, f"{entry['permalink']} has no content or no summary")
        links.append(entry["permalink"])
    named = must_be_built(links, pages, report, name)
    for path in sorted(named & set(NOT_IN_SEARCH)):
        report.bad(name, f"lists {path}, which is a tool, not a result")
    return named


def check_sitemap(build_dir, pages, redirects, report):
    """
    The sitemap parses and lists only real pages, never a redirect.

    :returns: the set of paths the sitemap names
    """
    name = "sitemap.xml"
    try:
        root = parse_xml(build_dir / name)
    except (ET.ParseError, ValueError, OSError) as error:
        report.bad(name, f"does not parse as XML: {error}")
        return set()
    locs = [node.text.strip() for node in root.iter() if node.tag.endswith("}loc") and node.text]
    if not locs:
        report.bad(name, "lists no addresses")
        return set()
    for loc in locs:
        if site_path(loc) in redirects:
            report.bad(name, f"lists {site_path(loc)}, which is only a redirect")
    return must_be_built([loc for loc in locs if site_path(loc) not in redirects],
                         pages, report, name)


def check_llms(build_dir, pages, report):
    """
    Both LLM exports have their heading and name only built pages.

    :returns: (paths named by llms.txt, paths named by llms-full.txt)
    """
    named = []
    patterns = (("llms.txt", r"\]\((https?://[^)\s]+)\)"),
                ("llms-full.txt", r"^URL: (\S+)$"))
    for name, pattern in patterns:
        try:
            with open(build_dir / name, encoding="utf-8") as handle:
                text = handle.read()
        except OSError as error:
            report.bad(name, f"can not be read: {error}")
            named.append(set())
            continue
        if not text.startswith("# "):
            report.bad(name, "does not start with a heading")
        links = [link for link in re.findall(pattern, text, re.MULTILINE)
                 if site_path(link) is not None and site_path(link).endswith("/")]
        if not links:
            report.bad(name, "names no pages on this site")
        named.append(must_be_built(links, pages, report, name))
    return named[0], named[1]


def check_files(build_dir, report):
    """
    Every output exists and has something in it.

    :returns: True when all of them are there
    """
    whole = True
    for name in ENDPOINTS:
        target = build_dir / name
        if not target.is_file() or target.stat().st_size == 0:
            report.bad(name, "is missing or empty")
            whole = False
        else:
            report.ok()
    return whole


def check_host(base_url, report):
    """
    Ask a running host for every output: it answers 200 and calls the file
    what it is. Only http and https are asked; anything else is refused.

    :param base_url: where the site is being served
    :param report: the Report to write to
    :returns: False when the address is not one this will fetch
    """
    parts = urllib.parse.urlsplit(base_url)
    if parts.scheme not in ("http", "https") or not parts.netloc:
        LOG.error("refusing to fetch %s: only http and https addresses are asked", base_url)
        return False
    for name, families in ENDPOINTS.items():
        address = base_url.rstrip("/") + "/" + name
        try:
            # The scheme was checked above, so this never opens a local file.
            with urllib.request.urlopen(address, timeout=20) as response:  # nosec B310
                status = response.status
                content_type = response.headers.get_content_type()
        except urllib.error.HTTPError as error:
            report.bad(address, f"answered {error.code}")
            continue
        except (urllib.error.URLError, OSError) as error:
            LOG.exception("could not reach %s", address)
            report.bad(address, f"could not be reached: {error}")
            continue
        if status != 200:
            report.bad(address, f"answered {status}")
        elif content_type not in families:
            report.bad(address, f"is served as {content_type}, "
                                f"expected one of {', '.join(families)}")
        else:
            report.ok()
            print(f"200    {address}  {content_type}")
    return True


def main():
    """Read the build, check every output, print what was found."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("build_dir", type=pathlib.Path, help="the folder hugo wrote")
    parser.add_argument("--base-url", help="also ask this running host for each output "
                                           "(status 200 and content type)")
    args = parser.parse_args()

    if not args.build_dir.is_dir():
        LOG.error("%s is not a folder... nothing was checked.", args.build_dir)
        sys.exit(EXIT_USAGE)

    print(f"reading the outputs in {args.build_dir}...")
    pages, redirects = read_pages(args.build_dir)
    posts = {path for path in pages if kind_of(path) == "post"}
    products = {path for path in pages if kind_of(path) == "product"}
    if not pages or not posts or not products:
        LOG.error("found %d pages, %d posts, %d products... nothing to check against.",
                  len(pages), len(posts), len(products))
        sys.exit(EXIT_USAGE)

    report = Report()
    if check_files(args.build_dir, report):
        check_feed(args.build_dir, "index.xml", pages, report)
        in_posts_feed = check_feed(args.build_dir, "posts/index.xml", pages, report)
        must_cover(in_posts_feed, posts, report, "posts/index.xml", "post")
        in_search = check_search_index(args.build_dir, pages, report)
        must_cover(in_search, posts, report, "index.json", "post")
        must_cover(in_search, products, report, "index.json", "product")
        in_sitemap = check_sitemap(args.build_dir, pages, redirects, report)
        must_cover(in_sitemap, posts, report, "sitemap.xml", "post")
        must_cover(in_sitemap, products, report, "sitemap.xml", "product")
        in_llms, in_llms_full = check_llms(args.build_dir, pages, report)
        must_cover(in_llms, posts, report, "llms.txt", "post")
        must_cover(in_llms, products, report, "llms.txt", "product")
        must_cover(in_llms_full, posts, report, "llms-full.txt", "post")
        must_cover(in_llms_full, products, report, "llms-full.txt", "product")

    blocks = check_structured_data(pages, report)
    if blocks == 0:
        LOG.error("read no structured data at all... the reader is broken or the pages are.")
        sys.exit(EXIT_USAGE)

    if args.base_url and not check_host(args.base_url, report):
        sys.exit(EXIT_USAGE)

    print(f"pages={len(pages)} posts={len(posts)} products={len(products)} "
          f"redirects={len(redirects)} jsonld_blocks={blocks} "
          f"checked={report.checked} wrong={len(report.wrong)}")
    if report.wrong:
        print("the outputs did not hold.")
        sys.exit(EXIT_WRONG)
    print("the outputs held.")
    sys.exit(EXIT_OK)


if __name__ == '__main__':
    main()
