# Preencha pelo primeiro passo da stack 00 no Residência App.
# Declare as versões e um único provider AWS para a conta do laboratório.
# O roteiro usa us-east-1 e valores literais com placeholders para substituir.
terraform {
  required_version = ">= 1.10.0, < 2.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region              = "us-east-1"
  profile             = "devops-curso"
  allowed_account_ids = ["043309356024"]
}