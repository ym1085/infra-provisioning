mock_provider "aws" {
  override_during = plan

  mock_resource "aws_eip" {
    defaults = { id = "eipalloc-00000000000000001" }
  }

  mock_resource "aws_nat_gateway" {
    defaults = { id = "nat-00000000000000001" }
  }

  override_resource {
    target = aws_route_table.private_route_table
    values = { id = "rtb-00000000000000001" }
  }

  override_resource {
    target = aws_subnet.public_subnet[0]
    values = { id = "subnet-00000000000000001" }
  }
}

variables {
  project_name         = "example"
  env                  = "dev"
  vpc_cidr             = "10.201.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  availability_zones   = ["ap-northeast-2a", "ap-northeast-2c"]
  public_subnets_cidr  = ["10.201.0.0/24", "10.201.1.0/24"]
  private_subnets_cidr = ["10.201.16.0/20", "10.201.32.0/20"]
  tags                 = { Project = "example" }
}

run "preserve_defaults" {
  command = plan

  assert {
    condition = (
      length(aws_eip.nat) == 0 &&
      length(aws_nat_gateway.shared) == 0 &&
      length(aws_route.private_default) == 0
    )
    error_message = "기본 설정에서는 NAT와 탄력적 IP, 프라이빗 기본 경로를 생성하지 않아야 합니다."
  }

  assert {
    condition = (
      aws_subnet.public_subnet[0].tags == tomap({ Project = "example", Name = "example-sub-pub-dev-01" }) &&
      aws_subnet.private_subnet[1].tags == tomap({ Project = "example", Name = "example-sub-pri-dev-02" })
    )
    error_message = "서브넷의 기존 이름과 공통 태그를 유지해야 합니다."
  }
}

run "share_nat_and_separate_subnet_roles" {
  command = plan

  variables {
    enable_single_nat_gateway = true
    public_subnet_tags        = { "kubernetes.io/role/elb" = "1" }
    private_subnet_tags       = { "kubernetes.io/role/internal-elb" = "1" }
  }

  assert {
    condition = (
      length(aws_eip.nat) == 1 &&
      length(aws_nat_gateway.shared) == 1 &&
      aws_nat_gateway.shared[0].allocation_id == aws_eip.nat[0].id &&
      aws_nat_gateway.shared[0].subnet_id == aws_subnet.public_subnet[0].id
    )
    error_message = "첫 퍼블릭 서브넷에 탄력적 IP를 연결한 NAT 게이트웨이 하나가 필요합니다."
  }

  assert {
    condition = (
      length(aws_route.private_default) == 1 &&
      aws_route.private_default[0].destination_cidr_block == "0.0.0.0/0" &&
      aws_route.private_default[0].nat_gateway_id == aws_nat_gateway.shared[0].id &&
      aws_route.private_default[0].route_table_id == aws_route_table.private_route_table.id &&
      alltrue([
        for association in aws_route_table_association.private_route_table_association :
        association.route_table_id == aws_route_table.private_route_table.id
      ])
    )
    error_message = "모든 프라이빗 서브넷에서 NAT 게이트웨이로 향하는 기본 경로를 공유해야 합니다."
  }

  assert {
    condition = alltrue([
      for subnet in aws_subnet.public_subnet :
      subnet.tags["kubernetes.io/role/elb"] == "1" &&
      !contains(keys(subnet.tags), "kubernetes.io/role/internal-elb")
    ])
    error_message = "퍼블릭 서브넷에는 외부 로드밸런서 검색 태그만 지정해야 합니다."
  }

  assert {
    condition = alltrue([
      for subnet in aws_subnet.private_subnet :
      subnet.tags["kubernetes.io/role/internal-elb"] == "1" &&
      !contains(keys(subnet.tags), "kubernetes.io/role/elb")
    ])
    error_message = "프라이빗 서브넷에는 내부 로드밸런서 검색 태그만 지정해야 합니다."
  }
}

run "reject_duplicate_zones" {
  command = plan

  variables {
    availability_zones = ["ap-northeast-2a", "ap-northeast-2a"]
  }

  expect_failures = [var.availability_zones]
}

run "reject_unpaired_subnets" {
  command = plan

  variables {
    public_subnets_cidr  = ["10.201.0.0/24"]
    private_subnets_cidr = ["10.201.16.0/20", "10.201.32.0/20", "10.201.48.0/20"]
  }

  expect_failures = [var.public_subnets_cidr, var.private_subnets_cidr]
}
