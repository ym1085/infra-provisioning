mock_provider "aws" {
  override_during = plan

  mock_resource "aws_eip" {
    defaults = { id = "eipalloc-00000000000000001" }
  }

  mock_resource "aws_nat_gateway" {
    defaults = { id = "nat-00000000000000001" }
  }

  mock_resource "aws_vpc" {
    defaults = { id = "vpc-00000000000000001" }
  }

  mock_resource "aws_subnet" {
    defaults = { id = "subnet-00000000000000001" }
  }
}

variables {
  dev_aws_account_id = "000000000000"
}

run "network_outputs_by_zone" {
  command = plan

  assert {
    condition = (
      output.vpc_id == "vpc-00000000000000001" &&
      length(output.private_subnet_ids) == length(var.availability_zones) &&
      length(output.public_subnet_ids) == length(var.availability_zones) &&
      toset(keys(module.network.private_subnet_ids_by_zone)) == toset(var.availability_zones) &&
      toset(keys(module.network.public_subnet_ids_by_zone)) == toset(var.availability_zones)
    )
    error_message = "두 서브넷 목록은 전체 가용 영역명을 키로 유지해야 합니다."
  }
}

run "reject_duplicate_zones" {
  command = plan

  variables {
    availability_zones = ["ap-northeast-2a", "ap-northeast-2a"]
  }

  expect_failures = [var.availability_zones]
}

run "reject_extra_cidr" {
  command = plan

  variables {
    private_subnet_cidrs = ["10.76.16.0/20", "10.76.32.0/20", "10.76.48.0/20"]
  }

  expect_failures = [var.private_subnet_cidrs]
}

run "reject_multiple_shared_gateways" {
  command = plan

  variables {
    nat_gateway_count = 2
  }

  expect_failures = [var.nat_gateway_count]
}

run "reject_invalid_dev_account" {
  command = plan

  variables {
    dev_aws_account_id = "dev"
  }

  expect_failures = [var.dev_aws_account_id]
}
