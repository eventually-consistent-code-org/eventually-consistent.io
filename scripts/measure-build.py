#!/usr/bin/env python

"""
Purpose: Measures a production build: how many files, how many bytes, and
         what a few pages ask a browser to fetch. The cost estimate's
         planning numbers are set against what this prints.
Author(s): John Reed
"""

# Imports
import argparse
import logging
import pathlib
import re
import sys


# Log generator
logging.basicConfig(format="%(asctime)s - %(levelname)s - %(name)s - %(message)s")
LOG = logging.getLogger("root.measure_build")
LOG.setLevel(logging.INFO)


# Constants
EXIT_OK = 0
EXIT_USAGE = 2

# Pages to weigh: the home page, the journal and one product page
PAGES = ("index.html", "posts/index.html", "products/egad/index.html")

# A same-site file a page pulls in: stylesheet, script, image or font
LOCAL_ASSET = re.compile(
    r'(?:src|href)=["\']?(/[^"\'\s>]+\.(?:css|js|png|jpg|jpeg|svg|webp|avif|woff2|ico))')


def weigh(build, route):
    """
    Add up one page and the same-site files it names.

    :param build: the folder hugo wrote
    :param route: the page, as a path under the build
    :returns: (requests, bytes), or None when the page is not in the build
    """
    page = build / route
    if not page.is_file():
        return None
    with open(page, encoding="utf-8") as handle:
        text = handle.read()
    sizes = []
    for reference in sorted(set(LOCAL_ASSET.findall(text))):
        asset = (build / reference.lstrip("/")).resolve()
        # Stay inside the build folder, whatever the page says
        if build.resolve() in asset.parents and asset.is_file():
            sizes.append(asset.stat().st_size)
    return 1 + len(sizes), page.stat().st_size + sum(sizes)


def main():
    """Measure the build and print what was found."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("build_dir", type=pathlib.Path, help="the folder hugo wrote")
    args = parser.parse_args()

    if not (args.build_dir / "index.html").is_file():
        LOG.error("no index.html in %s... nothing was measured.", args.build_dir)
        sys.exit(EXIT_USAGE)

    print(f"measuring {args.build_dir}...")
    files = [path for path in args.build_dir.rglob("*") if path.is_file()]
    total = sum(path.stat().st_size for path in files)
    print(f"files={len(files)} megabytes={total / 1_048_576:.1f}")

    for route in PAGES:
        weight = weigh(args.build_dir, route)
        if weight is None:
            LOG.error("%s is not in the build... nothing was measured.", route)
            sys.exit(EXIT_USAGE)
        requests, size = weight
        print(f"{route}: requests={requests} kilobytes={size / 1024:.0f} (before compression)")

    print("build measured.")
    sys.exit(EXIT_OK)


if __name__ == '__main__':
    main()
