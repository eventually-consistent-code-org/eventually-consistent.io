# The firewall in front of the distribution.
#
# Why is there one at all, on a static site? Because a flat-rate plan needs
# it. The CloudFront guide says a distribution on a plan keeps a web ACL
# attached for as long as the plan lasts, and the plan API wants one web ACL
# beside the distribution to subscribe (both read 2026-12-20).
#
# It starts with no rules and lets everything through, so it changes nothing
# a visitor sees. Rules are a later decision; the Free plan covers five.
#
# It counts requests and keeps no samples of them. A sample is a visitor's
# address and what they asked for, and nobody here has a use for that.
#
# Taking it off again is not one edit: while the distribution is on a plan,
# the plan has to be cancelled first.

resource "aws_wafv2_web_acl" "site" {
  name        = "${var.project}-site"
  description = "In front of the site distribution. No rules yet, everything is let through."
  scope       = "CLOUDFRONT"

  default_action {
    allow {}
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "${var.project}-site"
    sampled_requests_enabled   = false
  }
}
