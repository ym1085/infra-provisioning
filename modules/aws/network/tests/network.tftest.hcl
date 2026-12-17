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
    target = aws_subnet.public_subnet["a"]
    values = { id = "subnet-00000000000000001" }
  }

  override_resource {
    target = aws_subnet.public_subnet["c"]
    values = { id = "subnet-00000000000000002" }
  }

  override_resource {
    target = aws_subnet.private_subnet["b"]
    values = { id = "subnet-00000000000000003" }
  }
}

variables {
  project_name         = "example"
  env                  = "dev"
  vpc_cidr             = "10.201.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  subnets = {
    a = {
      availability_zone = "ap-northeast-2a"
      public_cidr       = "10.201.0.0/24"
      private_cidr      = "10.201.16.0/20"
      name_suffix       = "01"
    }
    c = {
      availability_zone = "ap-northeast-2c"
      public_cidr       = "10.201.1.0/24"
      private_cidr      = "10.201.32.0/20"
      name_suffix       = "02"
    }
  }

  tags = { Project = "example" }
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
      aws_subnet.public_subnet["a"].tags == tomap({ Project = "example", Name = "example-sub-pub-dev-01" }) &&
      aws_subnet.private_subnet["c"].tags == tomap({ Project = "example", Name = "example-sub-pri-dev-02" })
    )
    error_message = "서브넷의 기존 이름과 공통 태그를 유지해야 합니다."
  }
}

run "share_nat_and_separate_subnet_roles" {
  command = plan

  variables {
    nat_gateway_zone    = "a"
    public_subnet_tags  = { "kubernetes.io/role/elb" = "1" }
    private_subnet_tags = { "kubernetes.io/role/internal-elb" = "1" }
  }

  assert {
    condition = (
      length(aws_eip.nat) == 1 &&
      length(aws_nat_gateway.shared) == 1 &&
      aws_nat_gateway.shared["shared"].allocation_id == aws_eip.nat["shared"].id &&
      aws_nat_gateway.shared["shared"].subnet_id == aws_subnet.public_subnet["a"].id
    )
    error_message = "지정한 영역의 퍼블릭 서브넷에 탄력적 IP를 연결한 NAT 게이트웨이 하나가 필요합니다."
  }

  assert {
    condition = (
      length(aws_route.private_default) == 1 &&
      aws_route.private_default["shared"].destination_cidr_block == "0.0.0.0/0" &&
      aws_route.private_default["shared"].nat_gateway_id == aws_nat_gateway.shared["shared"].id &&
      aws_route.private_default["shared"].route_table_id == aws_route_table.private_route_table.id &&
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

run "add_zone_before_existing_nat" {
  command = plan

  variables {
    nat_gateway_zone = "c"
    subnets = merge(var.subnets, {
      b = {
        availability_zone = "ap-northeast-2b"
        public_cidr       = "10.201.2.0/24"
        private_cidr      = "10.201.48.0/20"
        name_suffix       = "03"
      }
    })
  }

  assert {
    condition = (
      length(aws_subnet.public_subnet) == 3 &&
      length(aws_subnet.private_subnet) == 3 &&
      aws_subnet.private_subnet["c"].tags.Name == "example-sub-pri-dev-02" &&
      aws_subnet.public_subnet["c"].cidr_block == "10.201.1.0/24" &&
      aws_nat_gateway.shared["shared"].subnet_id == aws_subnet.public_subnet["c"].id &&
      aws_route_table_association.public_route_table_association["c"].subnet_id == output.public_subnet_ids_by_zone["c"] &&
      aws_route_table_association.private_route_table_association["b"].subnet_id == output.private_subnet_ids_by_zone["b"]
    )
    error_message = "가용 영역을 추가해도 기존 서브넷 이름, 연결 및 NAT 위치를 유지해야 합니다."
  }
}

run "reject_duplicate_zones" {
  command = plan

  variables {
    subnets = merge(var.subnets, { duplicate = var.subnets["a"] })
  }

  expect_failures = [var.subnets]
}

run "reject_unknown_nat_zone" {
  command = plan

  variables {
    nat_gateway_zone = "b"
  }

  expect_failures = [var.nat_gateway_zone]
}
