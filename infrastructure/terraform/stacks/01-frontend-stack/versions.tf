# Preencha versions.tf pelo roteiro da stack 01 no Residência App.
# Um único provider AWS, na mesma conta da stack 00, em us-east-1.
# Não há aliases nem configuração de DNS em outra conta.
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