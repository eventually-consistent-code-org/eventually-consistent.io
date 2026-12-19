#!/usr/bin/env python

"""
Purpose: Prove the redesign left every published post alone. Reads the posts
out of a built site and compares each one's address, title, date, tags, body
text and code against a baseline taken before the redesign started.
Author(s): John Reed
"""


# Imports
import argparse
import hashlib
import json
import logging
import pathlib
import re
import sys
from html.parser import HTMLParser
from types import MappingProxyType


# Constants
# What gets compared, and the words a person reads when one of them moved.
FIELDS = MappingProxyType({
    "title": "title",
    "date": "publication date",
    "tags": "tags",
    "body_sha256": "body text",
    "code_sha256": "code blocks",
})
# Elements that never close, so they must not move the nesting count.
VOID_TAGS = (
    "area", "base", "br", "col", "embed", "hr", "img", "input", "link",
    "meta", "source", "track", "wbr",
)
# The body of a post, in the theme's templates and in ours.
BODY_CLASS = "post-content"
DEFAULT_BASELINE = pathlib.Path(__file__).parent / "baseline" / "posts.json"
EXIT_OK = 0
EXIT_CHANGED = 1
EXIT_USAGE = 2


# Log generator
logging.basicConfig(format="%(asctime)s - %(levelname)s - %(name)s - %(message)s")
LOG = logging.getLogger("root.check_posts")
LOG.setLevel(logging.INFO)


class PostReader(HTMLParser):
    """
    Pulls the parts of one built post page that a reader would notice
    changing: the body text, the code, the tag links and the JSON-LD.
    """
    # One pass over the page collects four things and has to remember where
    # it is for each, so the attribute count is honest, not sprawl.
    # pylint: disable=too-many-instance-attributes

    def __init__(self):
        """Start with nothing collected."""
        super().__init__(convert_charrefs=True)
        self.body_depth = 0
        self.pre_depth = 0
        self.in_main = False
        self.in_jsonld = False
        self.body_text = []
        self.code_text = []
        self.tag_paths = set()
        self.jsonld = []
        self.bodies_seen = 0

    def handle_starttag(self, tag, attrs):
        """Track where we are: inside main, the body, a pre or a JSON-LD block."""
        attrs = dict(attrs)
        classes = (attrs.get("class") or "").split()
        if tag == "main":
            self.in_main = True
        if tag == "script" and attrs.get("type") == "application/ld+json":
            self.in_jsonld = True
            self.jsonld.append("")
        if self.in_main and tag == "a":
            path = site_path(attrs.get("href") or "")
            if path.startswith("/tags/") and path != "/tags/":
                self.tag_paths.add(path)
        # The body is the first element that carries the body class. Nested
        # divs inside it are counted so we know when it really ends.
        if self.body_depth:
            if tag == "div":
                self.body_depth += 1
        elif tag == "div" and BODY_CLASS in classes and not self.bodies_seen:
            self.body_depth = 1
            self.bodies_seen += 1
        if self.body_depth and tag == "pre":
            self.pre_depth += 1
        if self.body_depth and tag in ("br", "p", "li", "tr", "h1", "h2", "h3",
                                       "h4", "h5", "h6", "pre", "td", "th"):
            self.body_text.append(" ")

    def handle_endtag(self, tag):
        """Close whatever the start tag opened."""
        if tag == "main":
            self.in_main = False
        if tag == "script":
            self.in_jsonld = False
        if self.body_depth and tag == "pre" and self.pre_depth:
            self.pre_depth -= 1
            self.code_text.append("\n\x00\n")
        if self.body_depth and tag == "div":
            self.body_depth -= 1

    def handle_data(self, data):
        """Keep text that belongs to the body, the code or a JSON-LD block."""
        if self.in_jsonld:
            self.jsonld[-1] += data
            return
        if self.body_depth:
            self.body_text.append(data)
            if self.pre_depth:
                self.code_text.append(data)


def site_path(href):
    """
    Reduce a link to its path on this site, so an absolute address and a
    root-relative one compare equal.

    :param href: the href as written in the page
    :returns: the path, or an empty string for a link that leaves the site
    """
    match = re.match(r"^https?://[^/]+(/.*)?$", href)
    if match:
        return match.group(1) or "/"
    return href if href.startswith("/") else ""


def sha256(text):
    """Hash a string the same way every time."""
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def read_post(html_file, build_dir):
    """
    Turn one built post page into the record we compare.

    :param html_file: the post's index.html
    :param build_dir: the root of the build, to work out the address
    :returns: (address, record), or (address, None) when the page has no body
    """
    address = "/" + html_file.parent.relative_to(build_dir).as_posix() + "/"
    reader = PostReader()
    with open(html_file, encoding="utf-8") as handle:
        reader.feed(handle.read())
    if not reader.bodies_seen:
        return address, None

    # Title and date come from the page's own structured data, which is
    # what a search engine reads and does not depend on any template's markup.
    title, date = "", ""
    for block in reader.jsonld:
        try:
            data = json.loads(block)
        except ValueError:
            LOG.error("structured data does not parse: %s", address)
            continue
        if isinstance(data, dict) and "datePublished" in data:
            title = data.get("headline", "")
            date = data.get("datePublished", "")

    # Prose is compared with runs of whitespace folded, since a template may
    # re-wrap it. Code is compared exactly: whitespace in code is the code.
    body = re.sub(r"\s+", " ", "".join(reader.body_text)).strip()
    code = "".join(reader.code_text)
    record = {
        "title": title,
        "date": date,
        "tags": sorted(reader.tag_paths),
        "body_sha256": sha256(body),
        "body_chars": len(body),
        "code_sha256": sha256(code),
        "code_blocks": code.count("\x00"),
    }
    return address, record


def read_build(build_dir):
    """
    Read every post in a build.

    :param build_dir: the root of a built site
    :returns: a dict of address to record
    """
    posts = {}
    for html_file in sorted((build_dir / "posts").glob("*/index.html")):
        if html_file.parent.name == "page":
            continue
        address, record = read_post(html_file, build_dir)
        # A redirect page has no body; it is an alias, not a post.
        if record is None:
            continue
        posts[address] = record
    return posts


def compare(baseline, current):
    """
    Compare the posts in a build with the baseline.

    :param baseline: address to record, from the baseline file
    :param current: address to record, from the build
    :returns: the number of things that differ
    """
    wrong = 0
    for address, was in sorted(baseline.items()):
        now = current.get(address)
        if now is None:
            print(f"MISSING  {address} (in the baseline, not in this build)")
            wrong += 1
            continue
        moved = [words for field, words in FIELDS.items() if was.get(field) != now.get(field)]
        if moved:
            print(f"CHANGED  {address}: {', '.join(moved)}")
            wrong += 1
        else:
            print(f"same     {address}")
    for address in sorted(set(current) - set(baseline)):
        print(f"new      {address} (not in the baseline, nothing to compare)")
    return wrong


def main():
    """Read the build, then compare it with the baseline or write a new one."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("build", help="a built site, e.g. public")
    parser.add_argument("--baseline", default=str(DEFAULT_BASELINE),
                        help="the baseline file (default: scripts/baseline/posts.json)")
    parser.add_argument("--update", action="store_true",
                        help="write the baseline from this build and stop")
    args = parser.parse_args()

    build_dir = pathlib.Path(args.build)
    baseline_file = pathlib.Path(args.baseline)
    if not (build_dir / "posts").is_dir():
        LOG.error("no posts directory in %s, is that a built site?", build_dir)
        sys.exit(EXIT_USAGE)

    print("reading posts...")
    current = read_build(build_dir)
    # An empty read is a broken read, never a pass.
    if not current:
        LOG.error("found no posts in %s", build_dir)
        sys.exit(EXIT_USAGE)

    if args.update:
        baseline_file.parent.mkdir(parents=True, exist_ok=True)
        with open(baseline_file, "w", encoding="utf-8") as handle:
            json.dump(current, handle, indent=2, sort_keys=True)
            handle.write("\n")
        LOG.info("baseline %s rewritten with %d posts", baseline_file, len(current))
        print(f"baseline saved: {len(current)} posts.")
        sys.exit(EXIT_OK)

    if not baseline_file.is_file():
        LOG.error("no baseline at %s, make one with --update", baseline_file)
        sys.exit(EXIT_USAGE)
    with open(baseline_file, encoding="utf-8") as handle:
        baseline = json.load(handle)
    if not baseline:
        LOG.error("the baseline at %s is empty", baseline_file)
        sys.exit(EXIT_USAGE)

    wrong = compare(baseline, current)
    print(f"baseline={len(baseline)} build={len(current)} "
          f"new={len(set(current) - set(baseline))} wrong={wrong}")
    if wrong:
        print("a published post changed.")
        sys.exit(EXIT_CHANGED)
    print("every published post is as it was.")
    sys.exit(EXIT_OK)


if __name__ == '__main__':
    main()
