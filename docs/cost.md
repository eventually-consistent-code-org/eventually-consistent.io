# What hosting on AWS would cost

Know the bill before there is one. This is the estimate for moving the site
from GitHub Pages to AWS, the budget alarms proposed to go with it, and the
logging decision. Nothing here has been bought, provisioned or switched on.

## Outcome:

- **Pay-as-you-go, list price:** under $2 a month at 10,000 pageviews, about
  $11 at 100,000. Fifty cents of either is the DNS zone, which is already
  being paid for today.
- **On the flat-rate Free plan:** $0 a month for the CDN, the firewall and
  the DNS zone, and it fits up to roughly 50,000 pageviews a month by the
  planning numbers below.
- **Decided (owner, 2026-12-20):** start on the Free plan, with budget
  alarms at $5, $15 and $30 a month. If the site outgrows Free, the choice
  is Pro at $15 or pay-as-you-go, and the table below says which is cheaper
  at what volume.
- **Still a step, not a default:** the infrastructure code picks no plan.
  Subscribing the distribution is done by hand after it exists, and no
  budget is created until an alarm address is given.
- **Not on the Free plan yet (2026-12-22):** the subscription was asked
  for and refused, and refused again after the one thing the console named,
  a limit on edge locations, was taken off. Until that is settled the site
  is on pay-as-you-go, and the firewall the plan needed is billed on its
  own: $5.00 a month, by the hour, plus $0.60 per million requests (AWS
  price list, read 2026-12-20). That is the whole of the first alarm's
  $5, so expect that alarm if this is left as it is for a month.

## Is the move worth making at all?

Fair question, so here is the straight answer: for serving a static site,
GitHub Pages is enough. It is free, it is fast, and it has served this site
without trouble. The move is not about speed or money.

What the move buys:

- **Room to be a business.** GitHub's own limits page says Pages is "not
  intended for or allowed to be used as a free web-hosting service to run
  your online business" (GitHub Pages limits, read 2026-12-19). A studio
  site that sells software is on the wrong side of that sentence.
- **Real redirects.** Pages cannot answer a moved address with a 301. Every
  old address on this site is a small page that redirects in the browser.
- **Control of the response headers.** A content security policy, and the
  rest of the security headers, cannot be set on Pages.
- **A rollback that is a known artifact,** not a rebuild.

What it costs besides money: a second system to run, keys and roles to keep
tidy, and a bill that is small but is not zero.

## The estimate

Two planning volumes, both set far above what the site's own counter
measures today, so there is room before any of this needs redoing.

<!-- estimate:begin -->
| Line | 10,000 pageviews | 100,000 pageviews |
| --- | ---: | ---: |
| CloudFront transfer out | $0.83 | $8.30 |
| CloudFront HTTPS requests | $0.20 | $2.00 |
| CloudFront invalidations | $0.00 | $0.00 |
| S3 storage | $0.02 | $0.02 |
| S3 uploads from deploys | $0.18 | $0.18 |
| S3 reads by CloudFront | $0.01 | $0.08 |
| Route 53 hosted zone | $0.50 | $0.50 |
| Route 53 queries | $0.00 | $0.04 |
| **Pay-as-you-go, list price, a month** | **$1.75** | **$11.12** |
| Requests | 200,000 | 2,000,000 |
| Transfer | 9.8 GB | 97.7 GB |
| Fits the Free plan ($0 a month) | yes | over on requests |
| Fits the Pro plan ($15 a month) | yes | yes |

| Price | Unit | Read from | Read on |
| ---: | --- | --- | --- |
| $0.085 | per GB out, first 10 TB | AWS public price list (pricing.us-east-1.amazonaws.com) | 2026-12-19 |
| $0.01 | per 10,000 HTTPS requests | AWS public price list (pricing.us-east-1.amazonaws.com) | 2026-12-19 |
| $0.005 | per path, after 1,000 free a month | AWS public price list (pricing.us-east-1.amazonaws.com) | 2026-12-19 |
| $0.023 | per GB-month, S3 Standard | AWS public price list (pricing.us-east-1.amazonaws.com) | 2026-12-19 |
| $0.005 | per 1,000 PUT requests | AWS public price list (pricing.us-east-1.amazonaws.com) | 2026-12-19 |
| $0.004 | per 10,000 GET requests | AWS public price list (pricing.us-east-1.amazonaws.com) | 2026-12-19 |
| $0.5 | per hosted zone a month | aws.amazon.com/route53/pricing | 2026-12-19 |
| $0.4 | per 1,000,000 standard queries | aws.amazon.com/route53/pricing | 2026-12-19 |
| $0 | a month, Free plan: 1,000,000 requests and 100 GB | CloudFront flat-rate pricing plans, CloudFront Developer Guide | 2026-12-19 |
| $15 | a month, Pro plan: 10,000,000 requests and 50,000 GB | CloudFront flat-rate pricing plans, CloudFront Developer Guide | 2026-12-19 |
<!-- estimate:end -->

`scripts/estimate-cost.py` produces that table from the prices in its own
constants, and `scripts/estimate-cost.py --check docs/cost.md` fails when the
table here and the sums disagree. A price read more than 120 days ago is
reported as stale.

### What the numbers assume

| Assumption | Planning number | Measured |
| --- | --- | --- |
| Requests per pageview | 20 | The home page asks this site for 6 files |
| Transfer per pageview | 1 MB | The home page and its files are 69 KB before compression |
| Files uploaded per deploy | 1,200 | A production build is 232 files |
| Deploys a month | 30 | Not measured. One a day is generous |
| Stored in S3 | 1 GB | A production build is 3.4 MB. The rest is old versions and kept artifacts |
| Paths invalidated a month | 300 | Not measured. The first 1,000 are free |
| Requests that reach S3 | 1 in 10 | Not measured. The rest are answered from cache |

Measured with `scripts/measure-build.py` on a production build, 2026-12-19.
Crawlers, feed readers and bots are not pageviews and are not in the site's
counter, which is one more reason the planning numbers sit high.

### What is not in the table

- **The always-free allowance.** As last documented, pay-as-you-go
  CloudFront includes 1 TB of transfer and 10 million requests a month at no
  charge, which would zero both CloudFront lines at either volume. That
  figure was not re-read on 2026-12-19, so it is a claim and the table does
  not lean on it.
- **The certificate.** Public certificates used with CloudFront have carried
  no charge. Same caveat: not re-read today.
- **Taxes,** and anything else already running in the account.
- **Logs.** Off by default; see below.
- **The edge function.** One small function runs on every request. On a
  flat-rate plan it is included. On pay-as-you-go it is billed per
  invocation at a rate that was not read today; at these volumes it has
  been cents.

## The plans, side by side

| | Free | Pro | Pay-as-you-go |
| --- | --- | --- | --- |
| Price a month | $0 | $15 | By use |
| Requests included | 1 million | 10 million | None; billed each |
| Transfer included | 100 GB | 50 TB | None; billed each |
| Going over | No overage charge; sustained overuse can be slowed | Same | You pay for it |
| Firewall rules | 5 | 25 | Billed separately |
| DNS zone and queries | Covered when attached | Covered | $0.50 a month and by query |
| S3 storage credit | 5 GB | 50 GB | None |
| Cache behaviors | 5 | 10 | By quota |

Source: CloudFront flat-rate pricing plans, CloudFront Developer Guide, and
the CloudFront pricing page, both read 2026-12-19.

Four things to know before choosing:

- **A plan is subscribed to, not declared.** The documentation describes the
  console, the CLI and a plan-management API. No resource for it was found
  in the infrastructure provider's documentation on 2026-12-19, so the code
  in this repository creates the distribution and the subscription is one
  deliberate step by the owner afterwards.
- **A plan needs a firewall on the distribution first.** The guide says a
  distribution on a plan must have a web ACL attached, and the plan API
  wants exactly one distribution and one web ACL to subscribe (both read
  2026-12-20). The stage 0 that was applied had no web ACL, so the
  subscription is not the one step it looked like on 2026-12-19: a web
  ACL has to exist and be attached before it, and it stays attached for
  as long as the plan does.
  The Free plan covers that web ACL and up to five rules in it. A web ACL
  with no plan around it is billed by the month and by the rule.
- **A plan rules out a few features,** staging distributions and real-time
  logs among them. The design here uses none of them.
- **Cancelling a paid plan** keeps the flat rate to the end of the billing
  cycle, then the distribution goes to pay-as-you-go. A Free plan cancels
  at once.

## Budget alarms (approved by the owner, 2026-12-20)

An alarm is there to tell you the forecast was wrong, so the thresholds sit
above the forecast and below anything that would hurt.

| Threshold a month | What it would mean |
| --- | --- |
| $5 | More than double the pay-as-you-go estimate at 10,000 pageviews. Look |
| $15 | The price of the Pro plan. Past this, Pro is the cheaper way to run |
| $30 | Something is wrong, or the site got popular. Either way, stop and read the bill |

Each sends an email at 80% forecast and at 100% actual. The infrastructure
code takes the three numbers and the address as variables, and creates no
budget until an address is given. A budget only counts what carries the
project's tag, so the tag has to be switched on for billing first
([deploy.md](deploy.md) has the step). The owner approved these three
thresholds on 2026-12-20.

## Logging decision

**Decision: no access logs at launch.**

- **Why:** an access log is a list of who asked for what, with an address
  beside each line. Today the host keeps that list and the owner never sees
  it, which is what the privacy page says. On AWS the owner would be the one
  holding it, so the default is not to keep one. The cookieless counter
  already answers "what got read."
- **The privacy page changes at cutover either way.** Its section on the
  host names GitHub Pages and quotes GitHub's logging. That has to be
  rewritten in the same change that moves the site.
- **What that costs:** no record to look at after an incident. The
  distribution's built-in metrics (requests, error rates, bytes) stay on,
  carry no visitor data and cost nothing extra.
- **If logs are ever switched on:** standard logs, to a private bucket,
  kept 30 days and then deleted by a lifecycle rule, with the privacy page
  changed in the same pull request. Never real-time logs, never a public
  bucket.
- **Deploys are logged regardless:** what was deployed, by which commit,
  when, and its checksum. That is a record of our own actions, not of
  visitors.

## TODO:

# - Owner: the Free plan refused the distribution (#33). Either find out
#   why and subscribe, or take the web ACL off: it is $5 a month alone
# - Read a budget after the tag has had a day, and see that it counts
# - Re-read the always-free allowance and the edge function rate, then
#   move them from claims into the price table
# - Re-run the measurement after the next big content change

More to come...
