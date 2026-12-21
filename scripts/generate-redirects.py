#!/usr/bin/env python

"""
Purpose: Builds the edge function's redirect list from the rows of
         docs/redirect-manifest.md, so there is one list of moved addresses
         and not two. With --check it fails when the committed list and the
         manifest disagree; with --build it also fails when the site builds
         an alias page the edge function would not answer the same way.
Author(s): John Reed
"""

# Imports
import argparse
import json
import logging
import pathlib
import re
import sys


# Log generator
logging.basicConfig(format="%(asctime)s - %(levelname)s - %(name)s - %(message)s")
LOG = logging.getLogger("root.generate_redirects")
LOG.setLevel(logging.INFO)


# Constants
EXIT_OK = 0
EXIT_DRIFT = 1
EXIT_UNUSABLE = 2

ROOT = pathlib.Path(__file__).resolve().parent.parent
MANIFEST = ROOT / "docs" / "redirect-manifest.md"
OUTPUT = ROOT / "infrastructure" / "terraform" / "functions" / "redirects.json"

# A manifest row: | `/from/` | today | `/to/` | mechanism | note |
ROW = re.compile(r"^\| `([^`]+)` \|([^|]*)\|([^|]*)\|")
# A path the edge function is allowed to redirect to: this site, nothing else
SAFE_PATH = re.compile(r"^/[A-Za-z0-9._~%!$&'()*+,;=:@/-]*$")
# The page Hugo writes for an alias, and the paginator's pointer to page one
REFRESH = re.compile(r"""http-equiv=["']?refresh["']?\s+content=["']?0;\s*url=([^"'>\s]+)""")
FIRST_PAGE = re.compile(r"^(.*)/page/1/$")


def read_manifest(manifest):
    """
    Read the moved addresses out of the manifest.

    :param manifest: path to docs/redirect-manifest.md
    :returns: (rows read, {old path: new path}) for the rows that moved
    """
    rows = 0
    moved = {}
    with open(manifest, encoding="utf-8") as handle:
        for line in handle:
            match = ROW.match(line)
            if not match:
                continue
            rows += 1
            source = match.group(1)
            target = match.group(3).strip().strip("`")
            if target in ("", "-", "\u2014") or target == source:
                continue
            for path in (source, target):
                if not SAFE_PATH.match(path) or "//" in path or "/../" in path:
                    LOG.error("row for %s has a path the edge may not use: %s", source, path)
                    sys.exit(EXIT_UNUSABLE)
            moved[source] = target
    return rows, moved


def one_hop(moved):
    """
    Point every old address straight at where it ends up.

    :param moved: {old path: new path}
    :returns: the same mapping with chains flattened
    """
    settled = {}
    for source, target in moved.items():
        seen = {source}
        while target in moved:
            if target in seen:
                LOG.error("redirect loop through %s", target)
                sys.exit(EXIT_UNUSABLE)
            seen.add(target)
            target = moved[target]
        settled[source] = target
    return dict(sorted(settled.items()))


def build_aliases(build):
    """
    Find every alias page in a build and where it points.

    :param build: the folder hugo wrote
    :returns: {alias path: destination path}
    """
    aliases = {}
    for page in sorted(build.rglob("index.html")):
        with open(page, encoding="utf-8") as handle:
            match = REFRESH.search(handle.read(800))
        if match:
            source = "/" + page.parent.relative_to(build).as_posix().strip(".")
            source = source if source.endswith("/") else source + "/"
            aliases[source] = re.sub(r"^https?://[^/]+", "", match.group(1))
    return aliases


def unanswered(aliases, settled):
    """
    List the alias pages the edge function would not send to the same place.

    :param aliases: {alias path: destination} from the build
    :param settled: the generated redirect list
    :returns: a list of plain-English findings
    """
    out = []
    for source, target in aliases.items():
        first = FIRST_PAGE.match(source)
        edge = settled.get(source, first.group(1) + "/" if first else None)
        if edge is None:
            out.append(f"{source} is an alias in the build and has no row in the manifest")
        elif edge != target:
            out.append(f"{source} goes to {target} in the build and {edge} at the edge")
    return out


def main():
    """Generate the list, or check the committed one."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true",
                        help="fail when the committed list is not what the manifest says")
    parser.add_argument("--build", type=pathlib.Path,
                        help="with --check: also hold a build's alias pages to the list")
    parser.add_argument("--manifest", type=pathlib.Path, default=MANIFEST)
    parser.add_argument("--output", type=pathlib.Path, default=OUTPUT)
    args = parser.parse_args()

    if not args.manifest.is_file():
        LOG.error("no manifest at %s... nothing was read.", args.manifest)
        sys.exit(EXIT_UNUSABLE)

    print("reading the redirect manifest...")
    rows, moved = read_manifest(args.manifest)
    if rows == 0 or not moved:
        # Reading nothing means the row pattern no longer matches the document
        LOG.error("rows=%s moved=%s... nothing usable was read.", rows, len(moved))
        sys.exit(EXIT_UNUSABLE)
    text = json.dumps(one_hop(moved), indent=2) + "\n"

    if not args.check:
        with open(args.output, "w", encoding="utf-8") as handle:
            handle.write(text)
        print(f"rows={rows} redirects={len(moved)}")
        print(f"redirect list saved to {args.output.relative_to(ROOT)}.")
        sys.exit(EXIT_OK)

    if not args.output.is_file():
        LOG.error("no generated list at %s... run this script without --check.", args.output)
        sys.exit(EXIT_UNUSABLE)
    with open(args.output, encoding="utf-8") as handle:
        drift = 0 if handle.read() == text else 1
    findings = []
    aliases = {}
    if args.build:
        aliases = build_aliases(args.build)
        if not aliases:
            LOG.error("no alias pages in %s... nothing was compared.", args.build)
            sys.exit(EXIT_UNUSABLE)
        findings = unanswered(aliases, json.loads(text))
        for finding in findings:
            print(f"WRONG  {finding}")

    print(f"rows={rows} redirects={len(moved)} aliases={len(aliases)} "
          f"drift={drift} unanswered={len(findings)}")
    if drift:
        print("the committed redirect list is not what the manifest says... regenerate it.")
    if drift or findings:
        sys.exit(EXIT_DRIFT)
    print("the edge redirects match the manifest.")
    sys.exit(EXIT_OK)


if __name__ == '__main__':
    main()
