#***************************************************************************
# The distribution: one private origin, one behavior, one edge function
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

# How long the edge keeps a file is decided per file, by the Cache-Control
# header the deploy sets (scripts/deploy-site.sh). The policy only sets the
# limits, and keeps cookies, headers and query strings out of the cache key.
resource "aws_cloudfront_cache_policy" "site" {
  name        = "${var.project}-site"
  comment     = "Origin Cache-Control decides; nothing varies the cache key."
  min_ttl     = 0
  default_ttl = 300
  max_ttl     = 31536000

  parameters_in_cache_key_and_forwarded_to_origin {
    enable_accept_encoding_brotli = true
    enable_accept_encoding_gzip   = true

    cookies_config {
      cookie_behavior = "none"
    }

    headers_config {
      header_behavior = "none"
    }

    query_strings_config {
      query_string_behavior = "none"
    }
  }
}

resource "aws_cloudfront_response_headers_policy" "site" {
  name    = "${var.project}-site"
  comment = "Security headers. The content security policy only reports, for now."

  security_headers_config {
    # Same promise GitHub Pages makes for the site today: a year, this host
    # only. Subdomains are left out on purpose, other things live on them.
    strict_transport_security {
      access_control_max_age_sec = 31556952
      include_subdomains         = false
      preload                    = false
      override                   = true
    }

    content_type_options {
      override = true
    }

    frame_options {
      frame_option = "DENY"
      override     = true
    }

    referrer_policy {
      referrer_policy = "strict-origin-when-cross-origin"
      override        = true
    }
  }

  custom_headers_config {
    items {
      header   = "Content-Security-Policy-Report-Only"
      value    = var.content_security_policy
      override = true
    }

    items {
      header   = "Permissions-Policy"
      value    = "camera=(), geolocation=(), microphone=(), payment=()"
      override = true
    }
  }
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
    cache_policy_id            = aws_cloudfront_cache_policy.site.id
    response_headers_policy_id = aws_cloudfront_response_headers_policy.site.id

    function_association {
      event_type   = "viewer-request"
      function_arn = aws_cloudfront_function.viewer_request.arn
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
