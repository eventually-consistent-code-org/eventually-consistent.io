#!/usr/bin/env python

"""
Purpose: Reads an OpenTofu plan (tofu show -json) and holds it to what that
         stage of the move is allowed to do. The staging plan may not touch
         DNS or a certificate; the cutover plan may touch three records and
         the certificate's own, and nothing else in the zone.
Author(s): John Reed
"""

# Imports
from collections.abc import Mapping
import argparse
import json
import logging
import re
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
        "aws_cloudfront_function": 2,
        "aws_cloudfront_cache_policy": 0,
        "aws_cloudfront_origin_request_policy": 0,
        "aws_cloudfront_response_headers_policy": 0,
        "aws_wafv2_web_acl": 1,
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
        "aws_cloudfront_function": 2,
        "aws_cloudfront_cache_policy": 0,
        "aws_cloudfront_origin_request_policy": 0,
        "aws_cloudfront_response_headers_policy": 0,
        "aws_wafv2_web_acl": 1,
    }),
})

# The policies a behavior may name: AWS's own, by published id. The Free plan
# refuses any of ours (CloudFront guide, features by pricing plan tier, and
# the console's own words, both 2026-12-22)
MANAGED_POLICIES = MappingProxyType({
    "cache_policy_id": "658327ea-f89d-4fab-a63d-7e88639e58f6",
    "response_headers_policy_id": "67f7725c-6f97-4210-82d7-5512b31e9d03",
})

# The most rules the firewall may carry: what the Free plan covers
# (CloudFront guide, features by pricing plan tier, read 2026-12-20)
FIREWALL_RULES_MAX = 5

# When the two edge functions run: redirects going in, headers going out
EDGE_EVENTS = ("viewer-request", "viewer-response")

PUBLIC_SWITCHES = ("block_public_acls", "block_public_policy",
                   "ignore_public_acls", "restrict_public_buckets")

# What a role's trust has to pin, each to one exact value: who the token
# was made for, which repository and environment, and which branch
TOKEN_ISSUER = "token.actions.githubusercontent.com"
TRUST_CLAIMS = ("aud", "sub", "ref")

# How this repository's tokens name it: owner and repository each with its id
# (GitHub's OIDC reference, "immutable subject claims", read 2026-12-22)
SUBJECT = re.compile(r"repo:[^@/:]+@[0-9]+/[^@/:]+@[0-9]+:environment:[^:]+")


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


def unexpected_findings(_stage, address, values):
    """A plan against nothing should only create."""
    return [f"{address} would {values['actions']}, and the check only expects creates"]


def access_block_findings(_stage, address, values):
    """Every one of the four public-access switches has to be on."""
    return [f"{address} leaves {switch} off" for switch in PUBLIC_SWITCHES
            if values.get(switch) is not True]


def behavior_findings(address, values):
    """Every behavior uses AWS's own policies and runs both edge functions."""
    out = []
    behaviors = [*(values.get("default_cache_behavior") or [{}]),
                 *(values.get("ordered_cache_behavior") or [])]
    for behavior in behaviors:
        for key, managed in MANAGED_POLICIES.items():
            if behavior.get(key) != managed:
                out.append(f"{address}: {key} is not AWS's own, and the Free plan refuses that")
        if behavior.get("origin_request_policy_id"):
            out.append(f"{address} forwards more to the origin than it needs")
        events = tuple(sorted(item.get("event_type") or ""
                              for item in behavior.get("function_association") or []))
        if events != EDGE_EVENTS:
            out.append(f"{address} runs functions on {events}, not on {EDGE_EVENTS}")
    return out


def distribution_findings(stage, address, values):
    """http goes to https, and the site's names are attached only at cutover."""
    out = []
    behavior = (values.get("default_cache_behavior") or [{}])[0]
    if behavior.get("viewer_protocol_policy") != "redirect-to-https":
        out.append(f"{address} does not send http to https")
    aliases = values.get("aliases") or []
    if stage == "staging" and aliases:
        out.append(f"{address} answers for {aliases} in the staging plan")
    if stage == "cutover" and len(aliases) != 2:
        out.append(f"{address} answers for {aliases}, not the apex and www")
    # A firewall that is still to be made is not in the values yet: the key
    # is simply absent. Present and empty means nobody attached one.
    if not values.get("web_acl_id", "known after apply"):
        out.append(f"{address} has no firewall attached, and a flat-rate plan needs one")
    price_class = values.get("price_class")
    if price_class != "PriceClass_All":
        out.append(f"{address} is limited to {price_class}, and a flat-rate plan refuses that")
    out.extend(behavior_findings(address, values))
    return out


def firewall_findings(_stage, address, values):
    """In front of CloudFront, letting through by default, within the plan's rules."""
    out = []
    if values.get("scope") != "CLOUDFRONT":
        out.append(f"{address} is not a firewall for CloudFront")
    default = (values.get("default_action") or [{}])[0]
    if not default.get("allow") or default.get("block"):
        out.append(f"{address} turns away what no rule matched: the whole site, with no rules")
    rules = len(values.get("rule") or [])
    if rules > FIREWALL_RULES_MAX:
        out.append(f"{address} has {rules} rules, and the Free plan covers {FIREWALL_RULES_MAX}")
    return out


def record_findings(_stage, address, values):
    """Mail records and the zone's own records are never this code's to touch."""
    if values.get("type") in ("MX", "TXT", "NS", "SOA"):
        return [f"{address} is a {values['type']} record: mail and the zone are off limits"]
    return []


def trust_findings(stage, address, values):
    """
    Who may take a role: every claim in TRUST_CLAIMS pinned to one exact value.

    The policy is only readable in a plan when the identity provider already
    exists, which is how the cutover plan is run. There, not being able to
    read it is a finding, never a pass.
    """
    document = values.get("assume_role_policy")
    if not document:
        if stage == "cutover":
            return [f"{address}: who may take it is not readable in the plan, so not checked"]
        return []

    out = []
    statements = json.loads(document).get("Statement", [])
    if isinstance(statements, Mapping):
        statements = [statements]
    if not statements:
        out.append(f"{address} has a trust policy with no statement in it")
    for statement in statements:
        exact = (statement.get("Condition") or {}).get("StringEquals") or {}
        for claim in TRUST_CLAIMS:
            value = exact.get(f"{TOKEN_ISSUER}:{claim}")
            if not isinstance(value, str) or "*" in value or "?" in value:
                out.append(f"{address} does not pin the token's {claim} to one exact value")
        subject = exact.get(f"{TOKEN_ISSUER}:sub")
        if isinstance(subject, str) and not SUBJECT.fullmatch(subject):
            out.append(f"{address} names the repository without its ids: GitHub's token has them")
    return out


RULES = MappingProxyType({
    "unexpected-action": unexpected_findings,
    "aws_s3_bucket_public_access_block": access_block_findings,
    "aws_cloudfront_distribution": distribution_findings,
    "aws_wafv2_web_acl": firewall_findings,
    "aws_route53_record": record_findings,
    "aws_iam_role": trust_findings,
})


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
        if kind in RULES:
            out.extend(RULES[kind](stage, address, values))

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
