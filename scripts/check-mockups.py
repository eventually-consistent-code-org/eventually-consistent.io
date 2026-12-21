#!/usr/bin/env python

"""
Purpose: Holds the built site to one promise: a design mockup is never shown
         as if it were a screenshot. Every picture served from /img/mockups/
         has to sit in a mockup figure whose caption opens with the label.
Author(s): John Reed
"""

# Imports
import argparse
import logging
import pathlib
import sys
from html.parser import HTMLParser


# Log generator
logging.basicConfig(format="%(asctime)s - %(levelname)s - %(name)s - %(message)s")
LOG = logging.getLogger("root.check_mockups")
LOG.setLevel(logging.INFO)


# Constants
EXIT_OK = 0
EXIT_WRONG = 1
EXIT_UNUSABLE = 2

# Where mockups live, and the words every one of them carries
MOCKUP_PATH = "/img/mockups/"
LABEL = "Design mockup, not a screenshot."


class MockupFinder(HTMLParser):
    """Walks one page and writes down every mockup picture and its caption."""

    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.found = []
        self.figure = None
        self.in_caption = False

    def handle_starttag(self, tag, attrs):
        """Track mockup figures, their captions and any mockup picture."""
        attributes = dict(attrs)
        if tag == "figure" and "mockup" in (attributes.get("class") or "").split():
            self.figure = {"sources": [], "caption": ""}
        elif tag == "figcaption" and self.figure is not None:
            self.in_caption = True
        elif tag == "img" and MOCKUP_PATH in (attributes.get("src") or ""):
            picture = {"src": attributes["src"], "alt": attributes.get("alt") or "",
                       "figure": self.figure}
            self.found.append(picture)

    def handle_endtag(self, tag):
        """Close the caption and the figure when their tags close."""
        if tag == "figcaption":
            self.in_caption = False
        elif tag == "figure":
            self.figure = None

    def handle_data(self, data):
        """Collect the caption's words."""
        if self.in_caption and self.figure is not None:
            self.figure["caption"] += data


def problems(build, picture):
    """
    Say what is wrong with one mockup picture.

    :param build: the folder hugo wrote
    :param picture: one picture a page shows from the mockups folder
    :returns: a list of plain-English findings, empty when it is fine
    """
    out = []
    if picture["figure"] is None:
        out.append("is not inside a mockup figure")
    elif not " ".join(picture["figure"]["caption"].split()).startswith(LABEL):
        out.append(f'has a caption that does not open with "{LABEL}"')
    if not picture["alt"].strip():
        out.append("has no alt text")
    served = picture["src"][picture["src"].index(MOCKUP_PATH):].lstrip("/")
    target = (build / served).resolve()
    # Stay inside the build folder, whatever the page says
    if build.resolve() not in target.parents or not target.is_file():
        out.append("points at a file that is not in the build")
    return out


def main():
    """Check every page in the build and report what was found."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("build_dir", type=pathlib.Path, help="the folder hugo wrote")
    args = parser.parse_args()

    pages = sorted(args.build_dir.rglob("*.html"))
    if not pages:
        LOG.error("no pages in %s... nothing was checked.", args.build_dir)
        sys.exit(EXIT_UNUSABLE)

    print(f"checking {len(pages)} pages for mockups...")
    mockups = 0
    wrong = 0
    for page in pages:
        finder = MockupFinder()
        with open(page, encoding="utf-8") as handle:
            finder.feed(handle.read())
        for picture in finder.found:
            mockups += 1
            for finding in problems(args.build_dir, picture):
                wrong += 1
                print(f"WRONG  {page.relative_to(args.build_dir)}: {picture['src']} {finding}")

    print(f"pages={len(pages)} mockups={mockups} wrong={wrong}")
    if mockups == 0:
        # Finding nothing means the check looked in the wrong place
        LOG.error("no mockups found in the build... nothing was checked.")
        sys.exit(EXIT_UNUSABLE)
    if wrong:
        print("at least one mockup is not labelled as one.")
        sys.exit(EXIT_WRONG)
    print("every mockup is labelled as one.")
    sys.exit(EXIT_OK)


if __name__ == '__main__':
    main()
