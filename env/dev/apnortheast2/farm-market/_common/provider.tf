terraform {
  required_version = "= 1.17.3"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.48.0"
    }
  }
}

variable "dev_aws_account_id" {
  description = "배포 전에 확인한 개발 계정 ID. Atlantis에서 별도로 주입한다."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[0-9]{12}$", var.dev_aws_account_id))
    error_message = "개발용 AWS 계정 ID 12자리를 지정하세요."
  }
}

provider "aws" {
  region              = "ap-northeast-2"
  profile             = "farm-market-dev"
  allowed_account_ids = [var.dev_aws_account_id]
}

locals {
  project = "farm-market"
  env     = "dev"
  tags = {
    Project     = local.project
    Environment = local.env
    ManagedBy   = "Terraform"
  }
}
