# Mesmo bucket da stack 00, com state próprio. Não use -migrate-state.
terraform {
  backend "s3" {
    bucket              = "residencia-state-bucket"
    key                 = "residencia-foundation/02-backend-stack.tfstate"
    region              = "us-east-1"
    profile             = "residencia-terraform-backend"
    allowed_account_ids = ["043309356024"]
    encrypt             = true
    use_lockfile        = true
  }
}
