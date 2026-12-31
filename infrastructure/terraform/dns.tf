#***************************************************************************
# DNS cutover (stage 4). Off by default. Three records, and only these three
#***************************************************************************
#
# Everything else in the zone (mail, verification records, other hosts) is
# not in this code and is never touched by it. allow_overwrite is on because
# the apex and www already exist, pointing at the old host: the cutover is
# these records changing hands. Undoing it means putting the old values back,
# which is a step in the cutover runbook, not something destroy does for you.
#
# Turning the switch off again would DELETE these records and take the site
# off the internet, so each one refuses to be destroyed. The way back is in
# docs/runbook.md.

locals {
  cutover = var.cutover_dns ? toset(["A", "AAAA"]) : toset([])
}

resource "aws_route53_record" "apex" {
  for_each = local.cutover

  zone_id         = var.hosted_zone_id
  name            = var.domain_name
  type            = each.value
  allow_overwrite = true

  alias {
    name                   = aws_cloudfront_distribution.site.domain_name
    zone_id                = aws_cloudfront_distribution.site.hosted_zone_id
    evaluate_target_health = false
  }

  lifecycle {
    prevent_destroy = true

    precondition {
      condition     = var.hosted_zone_id != "" && var.attach_domain
      error_message = "cutover_dns needs hosted_zone_id and attach_domain: the distribution has to answer for the domain before DNS points at it."
    }
  }
}

resource "aws_route53_record" "www" {
  count = var.cutover_dns ? 1 : 0

  zone_id         = var.hosted_zone_id
  name            = "www.${var.domain_name}"
  type            = "CNAME"
  ttl             = 300
  records         = [aws_cloudfront_distribution.site.domain_name]
  allow_overwrite = true

  lifecycle {
    prevent_destroy = true

    precondition {
      condition     = var.hosted_zone_id != "" && var.attach_domain
      error_message = "cutover_dns needs hosted_zone_id and attach_domain."
    }
  }
}
