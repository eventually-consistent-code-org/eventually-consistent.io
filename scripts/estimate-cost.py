#!/usr/bin/env python

"""
Purpose: Works out what hosting the site on AWS would cost a month, from
         list prices that each carry where they were read and when, and
         keeps the table in docs/cost.md from drifting away from the sums.
Author(s): John Reed
"""

# Imports
import argparse
import datetime
import logging
import pathlib
import sys
import types


# Log generator
logging.basicConfig(format="%(asctime)s - %(levelname)s - %(name)s - %(message)s")
LOG = logging.getLogger("root.estimate_cost")
LOG.setLevel(logging.INFO)


# Constants
EXIT_OK = 0
EXIT_DRIFT = 1
EXIT_USAGE = 2

BEGIN = "<!-- estimate:begin -->"
END = "<!-- estimate:end -->"

# A price older than this is reported as stale. It is reported, not failed:
# a pull request should not go red because a quarter went by.
STALE_AFTER_DAYS = 120

PRICE_LIST = "AWS public price list (pricing.us-east-1.amazonaws.com)"
PLAN_DOCS = "CloudFront flat-rate pricing plans, CloudFront Developer Guide"
R53_PAGE = "aws.amazon.com/route53/pricing"

# Pay-as-you-go list prices, US and us-east-1, in US dollars.
# name: (price, per how many, unit, where it was read, when)
PRICES = types.MappingProxyType({
    "transfer_gb": (0.085, 1, "GB out, first 10 TB", PRICE_LIST, "2026-12-19"),
    "https_requests": (0.01, 10_000, "HTTPS requests", PRICE_LIST, "2026-12-19"),
    "invalidation_path": (0.005, 1, "path, after 1,000 free a month", PRICE_LIST,
                          "2026-12-19"),
    "s3_storage_gb": (0.023, 1, "GB-month, S3 Standard", PRICE_LIST, "2026-12-19"),
    "s3_put": (0.005, 1_000, "PUT requests", PRICE_LIST, "2026-12-19"),
    "s3_get": (0.004, 10_000, "GET requests", PRICE_LIST, "2026-12-19"),
    "hosted_zone": (0.50, 1, "hosted zone a month", R53_PAGE, "2026-12-19"),
    "dns_queries": (0.40, 1_000_000, "standard queries", R53_PAGE, "2026-12-19"),
})

# The flat-rate plans: (dollars a month, requests allowed, GB allowed).
PLANS = types.MappingProxyType({
    "Free": (0, 1_000_000, 100),
    "Pro": (15, 10_000_000, 50_000),
})
PLANS_READ = "2026-12-19"

# What one month looks like. These are planning numbers, set well above
# what the site does today on purpose, and each one is said out loud in
# docs/cost.md.
ASSUMPTIONS = types.MappingProxyType({
    "requests_per_pageview": 20,
    "mb_per_pageview": 1.0,
    "deploys": 30,
    "files_per_deploy": 1_200,
    "stored_gb": 1.0,
    "invalidated_paths": 300,
    "origin_fetch_share": 0.10,
    "dns_queries_per_pageview": 1,
})

# Pageviews a month to price.
VOLUMES = (10_000, 100_000)


def cost(name, quantity):
    """
    Price a quantity of one thing at its list price.

    :param name: a key of PRICES
    :param quantity: how many units were used
    :returns: dollars
    """
    price, per, _, _, _ = PRICES[name]
    return price * quantity / per


def month(pageviews):
    """
    Work out one month at a given volume.

    :param pageviews: pageviews in the month
    :returns: (lines, requests, transfer_gb); lines is a tuple of
              (label, dollars) in the order they are printed
    """
    requests = pageviews * ASSUMPTIONS["requests_per_pageview"]
    transfer_gb = pageviews * ASSUMPTIONS["mb_per_pageview"] / 1024
    puts = ASSUMPTIONS["deploys"] * ASSUMPTIONS["files_per_deploy"]
    gets = requests * ASSUMPTIONS["origin_fetch_share"]
    paths_billed = max(0, ASSUMPTIONS["invalidated_paths"] - 1_000)
    queries = pageviews * ASSUMPTIONS["dns_queries_per_pageview"]
    lines = (
        ("CloudFront transfer out", cost("transfer_gb", transfer_gb)),
        ("CloudFront HTTPS requests", cost("https_requests", requests)),
        ("CloudFront invalidations", cost("invalidation_path", paths_billed)),
        ("S3 storage", cost("s3_storage_gb", ASSUMPTIONS["stored_gb"])),
        ("S3 uploads from deploys", cost("s3_put", puts)),
        ("S3 reads by CloudFront", cost("s3_get", gets)),
        ("Route 53 hosted zone", cost("hosted_zone", 1)),
        ("Route 53 queries", cost("dns_queries", queries)),
    )
    return lines, requests, transfer_gb


def fits(plan, requests, transfer_gb):
    """
    Say whether a month fits inside a flat-rate plan's allowance.

    :param plan: a key of PLANS
    :returns: "yes", or what it goes over
    """
    _, allowed_requests, allowed_gb = PLANS[plan]
    over = []
    if requests > allowed_requests:
        over.append("requests")
    if transfer_gb > allowed_gb:
        over.append("transfer")
    return "yes" if not over else "over on " + " and ".join(over)


def price_rows():
    """
    List every price with where it was read and when.

    :returns: the lines of the price table
    """
    out = ["| Price | Unit | Read from | Read on |", "| ---: | --- | --- | --- |"]
    for price, per, unit, source, read in PRICES.values():
        per_text = "" if per == 1 else f"{per:,} "
        out.append(f"| ${price} | per {per_text}{unit} | {source} | {read} |")
    for plan, (dollars, requests, gigabytes) in PLANS.items():
        out.append(f"| ${dollars} | a month, {plan} plan: {requests:,} requests and "
                   f"{gigabytes:,} GB | {PLAN_DOCS} | {PLANS_READ} |")
    return out


def render():
    """
    Build the estimate as Markdown.

    :returns: the text that belongs between the markers in docs/cost.md
    """
    months = [month(volume) for volume in VOLUMES]
    out = ["| Line | " + " | ".join(f"{v:,} pageviews" for v in VOLUMES) + " |",
           "| --- | " + " | ".join("---:" for _ in VOLUMES) + " |"]
    for row, (label, _) in enumerate(months[0][0]):
        cells = " | ".join(f"${m[0][row][1]:.2f}" for m in months)
        out.append(f"| {label} | {cells} |")
    totals = " | ".join(f"**${sum(d for _, d in m[0]):.2f}**" for m in months)
    out.append(f"| **Pay-as-you-go, list price, a month** | {totals} |")
    out.append(f"| Requests | {' | '.join(f'{m[1]:,}' for m in months)} |")
    out.append(f"| Transfer | {' | '.join(f'{m[2]:.1f} GB' for m in months)} |")
    for plan, (dollars, _, _) in PLANS.items():
        cells = " | ".join(fits(plan, m[1], m[2]) for m in months)
        out.append(f"| Fits the {plan} plan (${dollars} a month) | {cells} |")
    return "\n".join(out + [""] + price_rows())


def stale(today):
    """
    List the prices that were read too long ago to lean on.

    :param today: a datetime.date
    :returns: list of (name, read date) for every stale price
    """
    old = []
    reads = [(name, row[4]) for name, row in PRICES.items()] + [("plans", PLANS_READ)]
    for name, read in reads:
        age = today - datetime.date.fromisoformat(read)
        if age.days > STALE_AFTER_DAYS:
            old.append((name, read))
    return old


def check(path):
    """
    Compare the table in a document with the one the sums give.

    :param path: the document, with the two markers in it
    :returns: an exit code
    """
    try:
        with open(path, encoding="utf-8") as handle:
            text = handle.read()
    except OSError as error:
        LOG.error("%s can not be read: %s... nothing was checked.", path, error)
        return EXIT_USAGE

    if text.count(BEGIN) != 1 or text.count(END) != 1:
        LOG.error("%s needs one %s and one %s... nothing was checked.", path, BEGIN, END)
        return EXIT_USAGE

    written = text.split(BEGIN)[1].split(END)[0].strip()
    wanted = render().strip()
    old = stale(datetime.date.today())
    rows = len(wanted.splitlines())
    print(f"prices={len(PRICES)} plans={len(PLANS)} volumes={len(VOLUMES)} "
          f"rows={rows} stale={len(old)} drift={int(written != wanted)}")
    for name, read in old:
        print(f"stale  {name} was read on {read}; read it again before leaning on it")

    if written != wanted:
        got = written.splitlines()
        want = wanted.splitlines()
        for number in range(max(len(got), len(want))):
            ours = got[number] if number < len(got) else "(nothing)"
            theirs = want[number] if number < len(want) else "(nothing)"
            if ours != theirs:
                print(f"DRIFT  line {number + 1}")
                print(f"       the document says: {ours}")
                print(f"       the sums say:      {theirs}")
        print("the estimate in the document is not what the prices add up to.")
        return EXIT_DRIFT

    print("the estimate in the document matches the sums.")
    return EXIT_OK


def main():
    """Print the estimate, or check a document against it."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", type=pathlib.Path, metavar="DOCUMENT",
                        help="fail when the table in this document has drifted")
    args = parser.parse_args()

    if args.check:
        sys.exit(check(args.check))

    print(render())
    sys.exit(EXIT_OK)


if __name__ == '__main__':
    main()
