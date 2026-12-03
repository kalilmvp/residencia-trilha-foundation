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

variable "s3_bucket" {
  type = object({
    name              = string
    prevent_destroy   = bool
    enable_versioning = bool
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
  description = "The S3 bucket to use for the remote backend"
  default = {
    name              = "residencia-state-bucket"
    prevent_destroy   = false
    enable_versioning = true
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