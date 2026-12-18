terraform {
  required_version = "= 1.17.3"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.48.0"
    }
  }
}

provider "aws" {
  region              = var.aws_region
  profile             = "${var.project_name}-${var.env}"
  allowed_account_ids = [var.dev_aws_account_id]
}

locals {
  tags = {
    Project     = var.project_name
    Environment = var.env
    ManagedBy   = "terraform"
  }
}
