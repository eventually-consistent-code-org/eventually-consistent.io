#!/usr/bin/env python

"""
Purpose: read the color tokens out of assets/css/extended/00-tokens.css and
check every text/background pairing the components use against WCAG 2.2 AA.
A pairing that fails stops the script, so a token cannot be nudged into an
unreadable combination without somebody noticing.
Author(s): John Reed
"""


# Imports
import logging
import pathlib
import re
import sys
import types


# Log generator
logging.basicConfig(format="%(asctime)s - %(levelname)s - %(name)s - %(message)s")
LOG = logging.getLogger("root.check_contrast")
LOG.setLevel(logging.INFO)


# Constants
TOKENS_FILE = pathlib.Path(__file__).resolve().parent.parent / "assets/css/extended/00-tokens.css"

# WCAG 2.2 success criterion 1.4.3 (normal text) and 1.4.11 (non-text):
# https://www.w3.org/TR/WCAG22/#contrast-minimum
AA_TEXT = 4.5
AA_NON_TEXT = 3.0

# (foreground token, background token, minimum ratio, where it is used)
PAIRS = (
    ("--ec-ink", "--ec-canvas", AA_TEXT, "body text on the page"),
    ("--ec-ink", "--ec-surface", AA_TEXT, "body text on a card"),
    ("--ec-ink", "--ec-surface-tint", AA_TEXT, "nav link on its hover wash"),
    ("--ec-ink-2", "--ec-canvas", AA_TEXT, "secondary text on the page"),
    ("--ec-ink-2", "--ec-surface", AA_TEXT, "secondary text on a card"),
    ("--ec-accent", "--ec-canvas", AA_TEXT, "link on the page"),
    ("--ec-accent", "--ec-surface", AA_TEXT, "link on a card"),
    ("--ec-accent-lo", "--ec-surface-tint", AA_TEXT, "current nav item"),
    ("--ec-on-accent", "--ec-accent-hi", AA_TEXT, "gel button, lightest stop"),
    ("--ec-on-accent", "--ec-accent", AA_TEXT, "gel button, hover top stop"),
    ("--ec-on-accent", "--ec-accent-lo", AA_TEXT, "gel button, darkest stop"),
    ("--ec-ink", "--ec-code-bg", AA_TEXT, "inline code"),
    ("--ec-code-block-ink", "--ec-code-block-bg", AA_TEXT, "code block text"),
    ("--ec-code-comment", "--ec-code-block-bg", AA_TEXT, "code block comment"),
    ("--ec-ok-ink", "--ec-ok-bg", AA_TEXT, "status: ok"),
    ("--ec-info-ink", "--ec-info-bg", AA_TEXT, "status: info"),
    ("--ec-warn-ink", "--ec-warn-bg", AA_TEXT, "status: warn"),
    ("--ec-mute-ink", "--ec-mute-bg", AA_TEXT, "status: mute"),
    ("--ec-focus", "--ec-canvas", AA_NON_TEXT, "focus ring on the page"),
    ("--ec-focus", "--ec-surface", AA_NON_TEXT, "focus ring on a card"),
)

TOKEN_PATTERN = re.compile(r"(--ec-[a-z0-9-]+)\s*:\s*(#[0-9A-Fa-f]{6})\b")


def read_tokens(path):
    """
    Pull every six-digit hex color token out of the stylesheet.

    :param path: the tokens CSS file
    :returns: read-only mapping of token name to hex string
    """
    with open(path, encoding="utf-8") as handle:
        css = handle.read()

    return types.MappingProxyType(dict(TOKEN_PATTERN.findall(css)))


def luminance(hex_color):
    """
    Relative luminance per WCAG.

    :param hex_color: "#RRGGBB"
    :returns: float between 0 (black) and 1 (white)
    """
    def linear(pair):
        """One channel, two hex digits, made linear."""
        value = int(pair, 16) / 255
        return value / 12.92 if value <= 0.03928 else ((value + 0.055) / 1.055) ** 2.4

    red = linear(hex_color[1:3])
    green = linear(hex_color[3:5])
    blue = linear(hex_color[5:7])
    return 0.2126 * red + 0.7152 * green + 0.0722 * blue


def contrast(foreground, background):
    """
    Contrast ratio between two colors, lighter over darker.

    :param foreground: "#RRGGBB"
    :param background: "#RRGGBB"
    :returns: ratio from 1.0 to 21.0
    """
    first, second = luminance(foreground), luminance(background)
    lighter, darker = max(first, second), min(first, second)
    return (lighter + 0.05) / (darker + 0.05)


def main():
    """
    Check every pairing, print one line each, exit with the failure count.
    """
    if not TOKENS_FILE.is_file():
        LOG.error("tokens file not found: %s", TOKENS_FILE)
        sys.exit(2)

    tokens = read_tokens(TOKENS_FILE)

    # An empty match is a failure, never a pass
    if not tokens:
        LOG.error("no color tokens parsed from %s, nothing was checked", TOKENS_FILE)
        sys.exit(2)

    print(f"checking {len(PAIRS)} pairings against {len(tokens)} color tokens...")

    error_count = 0

    for foreground, background, minimum, usage in PAIRS:

        # A pairing that names a token the stylesheet no longer has is a
        # failure too: the check would otherwise quietly shrink.
        if foreground not in tokens or background not in tokens:
            missing = foreground if foreground not in tokens else background
            LOG.error("token %s is not defined (%s)", missing, usage)
            error_count += 1
            continue

        ratio = contrast(tokens[foreground], tokens[background])
        verdict = "ok  " if ratio >= minimum else "FAIL"

        print(f"{verdict} {ratio:5.2f}:1 (min {minimum}) {foreground} on {background}  {usage}")

        if ratio < minimum:
            error_count += 1

    print(f"pairings={len(PAIRS)} failed={error_count}")

    if error_count:
        print("contrast check failed.")
    else:
        print("contrast holds.")

    sys.exit(error_count)


if __name__ == '__main__':
    main()
