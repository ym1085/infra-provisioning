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

run "keep_existing_dev_network" {
  command = plan

  assert {
    condition = (
      output.vpc_id == output.networks["main"].vpc_id &&
      output.private_subnet_ids == [for id in output.networks["main"].private_subnet_ids_by_zone : id] &&
      output.public_subnet_ids == [for id in output.networks["main"].public_subnet_ids_by_zone : id]
    )
    error_message = "기존 단일 VPC 출력과 영역별 서브넷 ID가 일치해야 합니다."
  }
}

run "add_an_independent_vpc" {
  command = plan

  variables {
    networks = {
      main = {
        primary  = true
        vpc_cidr = "10.201.0.0/16"
        subnets = {
          c = { public_cidr = "10.201.1.0/24", private_cidr = "10.201.32.0/20", name_suffix = "02" }
          a = { public_cidr = "10.201.0.0/24", private_cidr = "10.201.16.0/20", name_suffix = "01" }
        }
      }

      analytics = {
        vpc_cidr = "10.202.0.0/16"
        subnets = {
          b = { public_cidr = "10.202.0.0/24", private_cidr = "10.202.16.0/20", name_suffix = "01" }
        }
      }
    }
  }

  override_resource {
    target          = module.network["analytics"].aws_vpc.this
    override_during = plan
    values          = { id = "vpc-00000000000000002" }
  }

  assert {
    condition = (
      length(module.network) == 2 &&
      output.networks["analytics"].vpc_id != output.networks["main"].vpc_id &&
      output.vpc_id == output.networks["main"].vpc_id &&
      keys(output.networks["main"].private_subnet_ids_by_zone) == ["a", "c"] &&
      keys(output.networks["analytics"].private_subnet_ids_by_zone) == ["b"]
    )
    error_message = "다른 VPC를 추가해도 기본 네트워크의 키와 출력은 그대로 유지해야 합니다."
  }
}

run "keep_primary_after_removing_second_vpc" {
  command = plan

  assert {
    condition     = keys(output.networks) == ["main"] && output.vpc_id == output.networks["main"].vpc_id
    error_message = "추가 네트워크 제거 후 기본 네트워크만 유지해야 합니다."
  }
}

run "reject_invalid_dev_account" {
  command = plan

  variables {
    dev_aws_account_id = "dev"
  }

  expect_failures = [var.dev_aws_account_id]
}
