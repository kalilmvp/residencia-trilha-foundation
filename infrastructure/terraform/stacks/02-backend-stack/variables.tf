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
    profile     = "residencia-terraform-backend"
    region      = "us-east-1"
    aws_account = "043309356024"
  }
}

variable "name_prefix" {
  type        = string
  description = "Prefix of every resource name. The provisioning role only allows residencia-f06-*"
  default     = "residencia-f06"
}

variable "frontend_origin" {
  type        = string
  description = "HTTPS origin of the frontend (stack 01) allowed by CORS"
  default     = "https://devops.residencia.kmvpsolutions.com"
}

variable "images_bucket_name" {
  type        = string
  description = "Product images bucket. Must match the name authorized in the provisioning role policy"
  default     = "residencia-f06-images-043309356024-us-east-1"
}

variable "alert_email" {
  type        = string
  description = "Email address that receives the DLQ alerts. Set it in the local terraform.tfvars"
  sensitive   = true
}
