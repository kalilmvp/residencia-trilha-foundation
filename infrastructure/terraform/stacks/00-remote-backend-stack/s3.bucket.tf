# Implemente os cinco recursos do roteiro da Sprint 5, um por passo:
# 1. aws_s3_bucket.state
# 2. aws_s3_bucket_public_access_block.state
# 3. aws_s3_bucket_ownership_controls.state
# 4. aws_s3_bucket_server_side_encryption_configuration.state
# 5. aws_s3_bucket_versioning.state
# Adicione os blocos completos ao final, preservando os anteriores.
# Esta stack cria um bucket novo e mantém seu próprio state local.
resource "aws_s3_bucket" "state" {
  bucket = var.s3_bucket.name

  lifecycle {
    prevent_destroy = false
  }
}

resource "aws_s3_bucket_public_access_block" "state" {
  bucket = aws_s3_bucket.state.id

  block_public_acls       = var.s3_bucket.public_access_block.block_public_acls
  block_public_policy     = var.s3_bucket.public_access_block.block_public_policy
  ignore_public_acls      = var.s3_bucket.public_access_block.ignore_public_acls
  restrict_public_buckets = var.s3_bucket.public_access_block.restrict_public_buckets
}

resource "aws_s3_bucket_ownership_controls" "state" {
  bucket = aws_s3_bucket.state.id

  rule {
    object_ownership = var.s3_bucket.ownership_controls.object_ownership
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "state" {
  bucket = aws_s3_bucket.state.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = var.s3_bucket.server_side_encryption_configuration.sse_algorithm
    }
  }
}

resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id

  versioning_configuration {
    status = var.s3_bucket.versioning_configuration.status
  }
}