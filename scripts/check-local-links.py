#!/usr/bin/env python

"""
Purpose: Prove that nothing on the site points at something that is not
there. Reads every page of a built site and follows each link, image,
stylesheet and script that stays on this site to the file it names, and
each "#anchor" to the element that carries it.
Author(s): John Reed
"""


# Imports
import argparse
import logging
import pathlib
import sys
import urllib.parse
from html.parser import HTMLParser


# Constants
SITE = "https://eventually-consistent.io"
# Which attribute of which element names something to fetch.
REFERENCES = (
    ("a", "href"),
    ("link", "href"),
    ("img", "src"),
    ("script", "src"),
    ("source", "src"),
    ("video", "poster"),
)
# Elements whose srcset lists more files, each followed by a size.
SRCSET_TAGS = ("img", "source")
# Addresses that are not files on any site.
SKIPPED_SCHEMES = ("mailto", "tel", "data")
# What is known to be missing, with the reason written beside it.
DEFAULT_KNOWN = pathlib.Path(__file__).parent / "baseline" / "local-links-known.txt"
EXIT_OK = 0
EXIT_BROKEN = 1
EXIT_USAGE = 2


# Log generator
logging.basicConfig(format="%(asctime)s - %(levelname)s - %(name)s - %(message)s")
LOG = logging.getLogger("root.check_local_links")
LOG.setLevel(logging.INFO)


class LinkReader(HTMLParser):
    """Collects what one page points at and what anchors it offers."""

    def __init__(self):
        """Start with nothing collected."""
        super().__init__(convert_charrefs=True)
        self.references = []
        self.anchors = set()
        self.is_redirect = False

    def handle_starttag(self, tag, attrs):
        """Remember every address the element names and every id it carries."""
        attrs = dict(attrs)
        if attrs.get("id"):
            self.anchors.add(attrs["id"])
        if tag == "a" and attrs.get("name"):
            self.anchors.add(attrs["name"])
        if tag == "meta" and (attrs.get("http-equiv") or "").lower() == "refresh":
            self.is_redirect = True
        for name, attribute in REFERENCES:
            if tag == name and attrs.get(attribute):
                self.references.append(attrs[attribute])
        if tag in SRCSET_TAGS and attrs.get("srcset"):
            for candidate in attrs["srcset"].split(","):
                parts = candidate.split()
                if parts:
                    self.references.append(parts[0])


def page_address(build_dir, html_file):
    """
    The address a built file is served at.

    :param build_dir: the folder hugo wrote
    :param html_file: one file inside it
    :returns: the path a browser asks for ("/posts/x/")
    """
    rel = "/" + html_file.relative_to(build_dir).as_posix()
    return rel[:-len("index.html")] if rel.endswith("/index.html") else rel


def resolve(reference, page):
    """
    Turn a reference found on a page into a path and an anchor on this site.

    :param reference: the raw attribute value
    :param page: the address of the page it was found on
    :returns: (path, anchor), or None when it leaves the site or is not a file
    """
    parts = urllib.parse.urlsplit(reference.strip())
    if parts.scheme in SKIPPED_SCHEMES:
        return None
    if parts.scheme or parts.netloc:
        if f"{parts.scheme}://{parts.netloc}" != SITE:
            return None
        path = parts.path or "/"
    else:
        path = urllib.parse.urlsplit(urllib.parse.urljoin(page, parts.path)).path if parts.path \
            else page
    return urllib.parse.unquote(path), urllib.parse.unquote(parts.fragment)


def target_file(build_dir, path):
    """
    The file a path is served from, kept inside the build folder.

    :param build_dir: the folder hugo wrote
    :param path: a path on this site
    :returns: the file, or None when there is none (or it climbs out)
    """
    candidate = (build_dir / path.lstrip("/")).resolve()
    if build_dir.resolve() not in (candidate, *candidate.parents):
        return None
    if candidate.is_dir():
        candidate = candidate / "index.html"
    return candidate if candidate.is_file() else None


def read_build(build_dir):
    """
    Read every HTML file in the build.

    :param build_dir: the folder hugo wrote
    :returns: {html file: LinkReader}
    """
    readers = {}
    for html_file in sorted(build_dir.rglob("*.html")):
        reader = LinkReader()
        with open(html_file, encoding="utf-8") as handle:
            reader.feed(handle.read())
        readers[html_file.resolve()] = reader
    return readers


def read_known(known_file):
    """
    Read the list of references that are known to be missing.

    :param known_file: the list, one "target | why | when" per line
    :returns: {target: why}; a line without a reason is refused
    """
    known = {}
    with open(known_file, encoding="utf-8") as handle:
        for line in handle:
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            fields = [field.strip() for field in line.split("|")]
            if len(fields) != 3 or not all(fields):
                raise ValueError(f"needs 'target | why | when': {line}")
            known[fields[0]] = fields[1]
    return known


def check(build_dir, readers):
    """
    Follow every reference on every real page.

    :param build_dir: the folder hugo wrote
    :param readers: {html file: LinkReader}
    :returns: (how many were followed, list of (page, reference, why, target))
    """
    followed = 0
    broken = []
    for html_file, reader in readers.items():
        if reader.is_redirect:
            continue
        page = page_address(build_dir.resolve(), html_file)
        for reference in reader.references:
            resolved = resolve(reference, page)
            if resolved is None:
                continue
            followed += 1
            path, anchor = resolved
            target = target_file(build_dir, path)
            if target is None:
                broken.append((page, reference, f"{path} is not in the build", path))
            elif anchor and target in readers and anchor not in readers[target].anchors:
                broken.append((page, reference, f"{path} has nothing with the id {anchor}",
                               f"{path}#{anchor}"))
    return followed, broken


def report(broken, known):
    """
    Print what is broken, what is known and what on the known list has
    gone stale, and stop the run when any of it needs a person.

    :param broken: list of (page, reference, why, target) from check()
    :param known: {target: why} from read_known()
    :returns: the counts, as text for the summary line
    """
    unknown = [item for item in broken if item[3] not in known]
    seen = {item[3] for item in broken}
    stale = sorted(set(known) - seen)
    for page, reference, why, _ in unknown:
        print(f"BROKEN {page}: {reference} ({why})")
    for target in sorted(seen & set(known)):
        count = sum(1 for item in broken if item[3] == target)
        print(f"known  {target} on {count} pages: {known[target]}")
    for target in stale:
        print(f"STALE  {target} is on the known list and nothing points at it any more")
    counts = f"broken={len(unknown)} known={len(seen & set(known))} stale={len(stale)}"
    if unknown or stale:
        print(counts)
        print("something on the site points at nothing, or the known list is out of date.")
        sys.exit(EXIT_BROKEN)
    return counts


def main():
    """Read the build, follow every local reference, print what is broken."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("build_dir", type=pathlib.Path, help="the folder hugo wrote")
    parser.add_argument("--known", type=pathlib.Path, default=DEFAULT_KNOWN,
                        help="the list of references known to be missing")
    args = parser.parse_args()

    if not args.build_dir.is_dir():
        LOG.error("%s is not a folder... nothing was checked.", args.build_dir)
        sys.exit(EXIT_USAGE)

    print(f"following the local links in {args.build_dir}...")
    readers = read_build(args.build_dir)
    pages = sum(1 for reader in readers.values() if not reader.is_redirect)
    followed, broken = check(args.build_dir, readers)
    if pages == 0 or followed == 0:
        LOG.error("found %d pages and %d local references... nothing was checked.",
                  pages, followed)
        sys.exit(EXIT_USAGE)

    try:
        known = read_known(args.known)
    except (OSError, ValueError) as error:
        LOG.error("the known list can not be used: %s... nothing was checked.", error)
        sys.exit(EXIT_USAGE)

    print(f"pages={pages} followed={followed} {report(broken, known)}")
    print("every local link, image and anchor is there.")
    sys.exit(EXIT_OK)


if __name__ == '__main__':
    main()
