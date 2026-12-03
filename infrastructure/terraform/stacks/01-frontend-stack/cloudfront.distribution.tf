# Implemente aws_cloudfront_distribution.frontend conforme o roteiro.
# Use origem REST S3, OAC, HTTPS, index.html e fallback de SPA.
# O domínio customizado usa o certificado validado do acm.validation.tf.
resource "aws_cloudfront_distribution" "frontend" {
  enabled             = true
  is_ipv6_enabled     = true
  default_root_object = var.cloudfront.default_root_object
  price_class         = var.cloudfront.price_class
  aliases             = [var.dns.domain_name]

  origin {
    domain_name              = aws_s3_bucket.frontend.bucket_regional_domain_name
    origin_id                = var.cloudfront.origin_id
    origin_access_control_id = aws_cloudfront_origin_access_control.frontend.id
  }

  default_cache_behavior {
    target_origin_id       = var.cloudfront.origin_id
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD", "OPTIONS"]
    cached_methods         = ["GET", "HEAD"]
    compress               = true
    cache_policy_id        = var.cloudfront.cache_policy_id
  }

  dynamic "custom_error_response" {
    for_each = toset(var.cloudfront.spa_error_codes)
    content {
      error_code            = custom_error_response.value
      response_code         = 200
      response_page_path    = "/${var.cloudfront.default_root_object}"
      error_caching_min_ttl = 0
    }
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    acm_certificate_arn      = aws_acm_certificate_validation.frontend.certificate_arn
    ssl_support_method       = var.cloudfront.viewer_certificate.ssl_support_method
    minimum_protocol_version = var.cloudfront.viewer_certificate.minimum_protocol_version
  }

  lifecycle {
    prevent_destroy = true
  }
}