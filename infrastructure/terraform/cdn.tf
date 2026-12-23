#***************************************************************************
# The distribution: one private origin, one behavior, two edge functions
#***************************************************************************

locals {
  origin_id = "site-bucket"

  # The function is one file with two placeholders. The tests fill them in
  # the same way (functions/viewer-request.test.js).
  viewer_request_code = replace(
    replace(file("${path.module}/functions/viewer-request.js"), "__CANONICAL_HOST__", var.domain_name),
    "__REDIRECTS__",
    jsonencode(jsondecode(file("${path.module}/functions/redirects.json")))
  )

  # What the ready-made headers policy below does not send, or sends weaker.
  # Lowercase names: CloudFront asks for that in a function.
  viewer_response_headers = {
    "content-security-policy-report-only" = var.content_security_policy
    "permissions-policy"                  = "camera=(), geolocation=(), microphone=(), payment=()"
    "x-frame-options"                     = "DENY"
  }

  viewer_response_code = replace(
    file("${path.module}/functions/viewer-response.js"),
    "__HEADERS__",
    jsonencode(local.viewer_response_headers)
  )

  # AWS's own policies, by their published ids. The Free plan refuses a
  # distribution with a cache or headers policy of our own (said by the
  # CloudFront console, 2026-12-22). They are written out, not looked up, so
  # the plan can be checked without asking AWS. Both read back 2026-12-22.
  #
  # CachingOptimized: nothing varies the cache key, and the Cache-Control
  # header the deploy sets on every file decides (scripts/deploy-site.sh),
  # between a second and a year.
  managed_cache_policy = "658327ea-f89d-4fab-a63d-7e88639e58f6"
  # SecurityHeadersPolicy: HSTS for a year on this host only, no sniffing,
  # a referrer policy, and framing by the site itself only.
  managed_headers_policy = "67f7725c-6f97-4210-82d7-5512b31e9d03"

  # Which certificate goes on the distribution. Validated here when this
  # code owns the validation records, taken as it stands when it does not.
  certificate_arn = (
    !var.attach_domain ? null :
    var.validate_with_dns ? one(aws_acm_certificate_validation.site[*].certificate_arn) :
    one(aws_acm_certificate.site[*].arn)
  )
}

# The bucket trusts the distribution, not a shared key
resource "aws_cloudfront_origin_access_control" "site" {
  name                              = "${var.project}-site"
  description                       = "The distribution signs its requests to the site bucket."
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

resource "aws_cloudfront_function" "viewer_request" {
  name    = "${var.project}-viewer-request"
  runtime = "cloudfront-js-2.0"
  comment = "Redirects moved addresses, then reads directories from index.html."
  publish = true
  code    = local.viewer_request_code
}

resource "aws_cloudfront_function" "viewer_response" {
  name    = "${var.project}-viewer-response"
  runtime = "cloudfront-js-2.0"
  comment = "Adds the security headers the managed policy does not send."
  publish = true
  code    = local.viewer_response_code
}

resource "aws_cloudfront_distribution" "site" {
  comment         = "${var.domain_name} static site"
  enabled         = true
  is_ipv6_enabled = true
  http_version    = "http2and3"
  # Every edge location. A flat-rate plan refuses a distribution that is
  # limited to fewer (said by the CloudFront console, 2026-12-22)
  price_class         = "PriceClass_All"
  default_root_object = "index.html"
  aliases             = var.attach_domain ? [var.domain_name, "www.${var.domain_name}"] : []
  # The firewall a flat-rate plan asks for. See firewall.tf
  web_acl_id = aws_wafv2_web_acl.site.arn

  origin {
    origin_id                = local.origin_id
    domain_name              = aws_s3_bucket.site.bucket_regional_domain_name
    origin_access_control_id = aws_cloudfront_origin_access_control.site.id
  }

  default_cache_behavior {
    target_origin_id           = local.origin_id
    allowed_methods            = ["GET", "HEAD"]
    cached_methods             = ["GET", "HEAD"]
    viewer_protocol_policy     = "redirect-to-https"
    compress                   = true
    cache_policy_id            = local.managed_cache_policy
    response_headers_policy_id = local.managed_headers_policy

    function_association {
      event_type   = "viewer-request"
      function_arn = aws_cloudfront_function.viewer_request.arn
    }

    function_association {
      event_type   = "viewer-response"
      function_arn = aws_cloudfront_function.viewer_response.arn
    }
  }

  # A page that is not there gets the site's own 404 page, and a 404 status
  custom_error_response {
    error_code            = 404
    response_code         = 404
    response_page_path    = "/404.html"
    error_caching_min_ttl = 60
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = !var.attach_domain
    acm_certificate_arn            = local.certificate_arn
    ssl_support_method             = var.attach_domain ? "sni-only" : null
    minimum_protocol_version       = var.attach_domain ? "TLSv1.2_2021" : "TLSv1"
  }

  lifecycle {
    precondition {
      condition     = !var.attach_domain || var.request_certificate
      error_message = "attach_domain needs request_certificate: there is no certificate to attach."
    }
  }
}
