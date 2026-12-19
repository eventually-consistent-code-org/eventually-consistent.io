#!/usr/bin/env python

"""
Purpose: Reads an OpenTofu plan (tofu show -json) and holds it to what that
         stage of the move is allowed to do. The staging plan may not touch
         DNS or a certificate; the cutover plan may touch three records and
         the certificate's own, and nothing else in the zone.
Author(s): John Reed
"""

# Imports
import argparse
import json
import logging
import sys
from types import MappingProxyType


# Log generator
logging.basicConfig(format="%(asctime)s - %(levelname)s - %(name)s - %(message)s")
LOG = logging.getLogger("root.check_plan")
LOG.setLevel(logging.INFO)


# Constants
EXIT_OK = 0
EXIT_WRONG = 1
EXIT_UNUSABLE = 2

# How many of each resource a stage may create. A type not named here has no
# limit; a type named with 0 may not appear at all.
EXPECTED = MappingProxyType({
    "staging": MappingProxyType({
        "aws_route53_record": 0,
        "aws_acm_certificate": 0,
        "aws_acm_certificate_validation": 0,
        "aws_s3_bucket": 2,
        "aws_s3_bucket_public_access_block": 2,
        "aws_cloudfront_distribution": 1,
        "aws_cloudfront_function": 1,
        "aws_iam_role": 1,
        "aws_budgets_budget": 3,
    }),
    "cutover": MappingProxyType({
        # apex A, apex AAAA, www, and one validation record per name
        "aws_route53_record": 5,
        "aws_acm_certificate": 1,
        "aws_acm_certificate_validation": 1,
        "aws_s3_bucket": 2,
        "aws_cloudfront_distribution": 1,
    }),
})


def planned(plan):
    """
    List what the plan would create.

    :param plan: the parsed output of tofu show -json
    :returns: [(type, address, values)] for every managed resource it creates
    """
    out = []
    for change in plan.get("resource_changes", []):
        if change.get("mode") != "managed":
            continue
        actions = change["change"]["actions"]
        if actions != ["create"]:
            # The check plans against an empty state: anything else is a surprise
            out.append(("unexpected-action", change["address"], {"actions": actions}))
            continue
        out.append((change["type"], change["address"], change["change"].get("after") or {}))
    return out


def findings(stage, resources):
    """
    Say what in the plan breaks the rules for a stage.

    :param stage: staging or cutover
    :param resources: what planned() returned
    :returns: a list of plain-English findings, empty when the plan holds
    """
    out = []
    counts = {}
    for kind, address, values in resources:
        counts[kind] = counts.get(kind, 0) + 1
        if kind == "unexpected-action":
            out.append(f"{address} would {values['actions']}, and the check only expects creates")
        elif kind == "aws_s3_bucket_public_access_block":
            for switch in ("block_public_acls", "block_public_policy",
                           "ignore_public_acls", "restrict_public_buckets"):
                if values.get(switch) is not True:
                    out.append(f"{address} leaves {switch} off")
        elif kind == "aws_cloudfront_distribution":
            behavior = (values.get("default_cache_behavior") or [{}])[0]
            if behavior.get("viewer_protocol_policy") != "redirect-to-https":
                out.append(f"{address} does not send http to https")
            aliases = values.get("aliases") or []
            if stage == "staging" and aliases:
                out.append(f"{address} answers for {aliases} in the staging plan")
            if stage == "cutover" and len(aliases) != 2:
                out.append(f"{address} answers for {aliases}, not the apex and www")
        elif kind == "aws_route53_record" and values.get("type") in ("MX", "TXT", "NS", "SOA"):
            out.append(f"{address} is a {values['type']} record: mail and the zone are off limits")

    for kind, wanted in EXPECTED[stage].items():
        if counts.get(kind, 0) != wanted:
            out.append(f"{kind}: the plan creates {counts.get(kind, 0)}, the stage {wanted}")
    return out


def main():
    """Check one plan against one stage."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("stage", choices=sorted(EXPECTED))
    parser.add_argument("plan_json", help="a file holding the output of tofu show -json")
    args = parser.parse_args()

    try:
        with open(args.plan_json, encoding="utf-8") as handle:
            plan = json.load(handle)
    except (OSError, json.JSONDecodeError):
        LOG.exception("the plan at %s could not be read... nothing was checked.", args.plan_json)
        sys.exit(EXIT_UNUSABLE)

    resources = planned(plan)
    if not resources:
        # A plan that creates nothing was not a plan of this code
        LOG.error("the %s plan creates nothing... nothing was checked.", args.stage)
        sys.exit(EXIT_UNUSABLE)

    wrong = findings(args.stage, resources)
    for finding in wrong:
        print(f"WRONG  {args.stage}: {finding}")
    print(f"stage={args.stage} creates={len(resources)} wrong={len(wrong)}")
    sys.exit(EXIT_WRONG if wrong else EXIT_OK)


if __name__ == '__main__':
    main()
