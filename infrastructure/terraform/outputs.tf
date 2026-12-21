#***************************************************************************
# Outputs: what the deploy workflow and the runbook need to know
#***************************************************************************

output "site_bucket" {
  description = "Where the site's files go."
  value       = aws_s3_bucket.site.id
}

output "artifact_bucket" {
  description = "Where each release's artifact and checksum are kept."
  value       = aws_s3_bucket.artifacts.id
}

output "distribution_id" {
  description = "The distribution to invalidate after a deploy."
  value       = aws_cloudfront_distribution.site.id
}

output "distribution_domain_name" {
  description = "The staging address, before the domain is attached."
  value       = aws_cloudfront_distribution.site.domain_name
}

output "deploy_role_arn" {
  description = "The role the deploy workflow takes."
  value       = aws_iam_role.deploy.arn
}

output "certificate_validation_records" {
  description = "The records that prove the domain, for creating by hand when validate_with_dns is off."
  value = var.request_certificate ? [
    for option in aws_acm_certificate.site[0].domain_validation_options : {
      name  = option.resource_record_name
      type  = option.resource_record_type
      value = option.resource_record_value
    }
  ] : []
}
