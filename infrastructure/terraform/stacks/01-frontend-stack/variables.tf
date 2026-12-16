# Reservado para o opcional 1: parametrizar a infraestrutura com variables.
# No roteiro principal, use os valores literais indicados em cada snippet.
variable "profile" {
  type = object({
    profile     = string
    region      = string
    aws_account = string
  })
  description = "The profile to use for the AWS CLI"
  default = {
    profile     = "devops-curso"
    region      = "us-east-1"
    aws_account = "043309356024"
  }
}

variable "dns" {
  type = object({
    zone_name       = string
    domain_name     = string
    validation_ttl  = number
    validation_type = string
  })
  description = "Route53 zone and frontend domain"
  default = {
    zone_name       = "kmvpsolutions.com"
    domain_name     = "devops.residencia.kmvpsolutions.com"
    validation_ttl  = 60
    validation_type = "DNS"
  }
}

variable "s3_bucket" {
  type = object({
    name = string
    public_access_block = object({
      block_public_acls       = bool
      block_public_policy     = bool
      ignore_public_acls      = bool
      restrict_public_buckets = bool
    })
    ownership_controls = object({
      object_ownership = string
    })
    server_side_encryption_configuration = object({
      sse_algorithm = string
    })
    versioning_configuration = object({
      status = string
    })
  })
  description = "The S3 bucket that hosts the frontend"
  default = {
    name = "residencia-kmvp-frontend-bucket"
    public_access_block = {
      block_public_acls       = true
      block_public_policy     = true
      ignore_public_acls      = true
      restrict_public_buckets = true
    }
    ownership_controls = {
      object_ownership = "BucketOwnerEnforced"
    }
    server_side_encryption_configuration = {
      sse_algorithm = "AES256"
    }
    versioning_configuration = {
      status = "Enabled"
    }
  }
}

variable "cloudfront" {
  type = object({
    default_root_object = string
    price_class         = string
    origin_id           = string
    cache_policy_id     = string
    spa_error_codes     = list(number)
    oac = object({
      name             = string
      origin_type      = string
      signing_behavior = string
      signing_protocol = string
    })
    viewer_certificate = object({
      ssl_support_method       = string
      minimum_protocol_version = string
    })
  })
  description = "The CloudFront distribution and its origin access control"
  default = {
    default_root_object = "index.html"
    price_class         = "PriceClass_100"
    origin_id           = "frontend-s3"
    cache_policy_id     = "658327ea-f89d-4fab-a63d-7e88639e58f6"
    spa_error_codes     = [403, 404]
    oac = {
      name             = "oac-residencia-kmvp-frontend-origin"
      origin_type      = "s3"
      signing_behavior = "always"
      signing_protocol = "sigv4"
    }
    viewer_certificate = {
      ssl_support_method       = "sni-only"
      minimum_protocol_version = "TLSv1.2_2021"
    }
  }
}
