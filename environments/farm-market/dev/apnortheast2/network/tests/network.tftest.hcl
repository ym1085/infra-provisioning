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
      output.networks.main.vpc_id == "vpc-00000000000000001" &&
      toset(keys(output.networks.main.private_subnet_ids_by_zone)) == toset(keys(var.networks.main.subnets)) &&
      toset(keys(output.networks.main.public_subnet_ids_by_zone)) == toset(keys(var.networks.main.subnets))
    )
    error_message = "각 VPC의 퍼블릭과 프라이빗 서브넷은 가용 영역 키를 유지해야 합니다."
  }
}

run "add_an_independent_vpc" {
  command = plan

  variables {
    networks = {
      main = {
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
      keys(output.networks["main"].private_subnet_ids_by_zone) == ["a", "c"] &&
      keys(output.networks["analytics"].private_subnet_ids_by_zone) == ["b"]
    )
    error_message = "다른 VPC를 추가해도 기본 네트워크의 키와 출력은 그대로 유지해야 합니다."
  }
}

run "keep_main_after_removing_second_vpc" {
  command = plan

  assert {
    condition     = keys(output.networks) == ["main"] && output.networks.main.vpc_id == run.network_outputs_by_zone.networks.main.vpc_id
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
