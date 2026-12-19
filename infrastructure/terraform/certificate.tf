#***************************************************************************
# The certificate (stages 1 and 2)
#***************************************************************************

resource "aws_acm_certificate" "site" {
  count = var.request_certificate ? 1 : 0

  domain_name               = var.domain_name
  subject_alternative_names = ["www.${var.domain_name}"]
  validation_method         = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

locals {
  # One validation record per name, keyed by the name so the plan is stable
  validation_records = var.request_certificate && var.validate_with_dns ? {
    for option in aws_acm_certificate.site[0].domain_validation_options : option.domain_name => {
      name  = option.resource_record_name
      type  = option.resource_record_type
      value = option.resource_record_value
    }
  } : {}
}

# These records prove the domain is ours. They change where nothing points.
resource "aws_route53_record" "validation" {
  for_each = local.validation_records

  zone_id         = var.hosted_zone_id
  name            = each.value.name
  type            = each.value.type
  ttl             = 300
  records         = [each.value.value]
  allow_overwrite = true

  lifecycle {
    precondition {
      condition     = var.hosted_zone_id != ""
      error_message = "validate_with_dns needs hosted_zone_id."
    }
  }
}

resource "aws_acm_certificate_validation" "site" {
  count = var.request_certificate && var.validate_with_dns ? 1 : 0

  certificate_arn         = aws_acm_certificate.site[0].arn
  validation_record_fqdns = [for record in aws_route53_record.validation : record.fqdn]
}
