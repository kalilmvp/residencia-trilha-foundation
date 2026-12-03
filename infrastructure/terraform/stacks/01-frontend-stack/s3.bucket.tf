# Implemente os recursos do bucket WEB pelos passos da Sprint 5:
# bucket, public access block, ownership controls, criptografia SSE-S3 e policy.
# Adicione os blocos completos, sem substituir os anteriores.
# A policy referencia a distribuição CloudFront definida no roteiro.
# Este não é o bucket de state da stack 00.
resource "aws_s3_bucket" "frontend" {
  bucket = var.s3_bucket.name

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_public_access_block" "frontend" {
  bucket                  = aws_s3_bucket.frontend.id
  block_public_acls       = var.s3_bucket.public_access_block.block_public_acls
  block_public_policy     = var.s3_bucket.public_access_block.block_public_policy
  ignore_public_acls      = var.s3_bucket.public_access_block.ignore_public_acls
  restrict_public_buckets = var.s3_bucket.public_access_block.restrict_public_buckets
}

resource "aws_s3_bucket_ownership_controls" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  rule {
    object_ownership = var.s3_bucket.ownership_controls.object_ownership
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = var.s3_bucket.server_side_encryption_configuration.sse_algorithm
    }
  }
}

resource "aws_s3_bucket_versioning" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  versioning_configuration {
    status = var.s3_bucket.versioning_configuration.status
  }
}

resource "aws_s3_bucket_policy" "frontend" {
  bucket = aws_s3_bucket.frontend.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "cloudfront.amazonaws.com" }
      Action    = "s3:GetObject"
      Resource  = "${aws_s3_bucket.frontend.arn}/*"
      Condition = {
        StringEquals = { "AWS:SourceArn" = aws_cloudfront_distribution.frontend.arn }
      }
    }]
  })

  depends_on = [aws_s3_bucket_public_access_block.frontend]
}