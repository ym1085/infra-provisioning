mock_provider "aws" {
  override_during = plan

  mock_resource "aws_security_group" {
    defaults = {
      id = "sg-00000000000000001"
    }
  }

  mock_data "aws_ami" {
    defaults = {
      id = "ami-00000000000000001"
    }
  }
}

variables {
  vpc_id               = "vpc-00000000000000001"
  availability_zones   = ["ap-northeast-2c", "ap-northeast-2a"]
  public_subnet_ids    = []
  private_subnet_ids   = ["subnet-00000000000000001", "subnet-00000000000000002"]
  iam_instance_profile = {}
  ec2_sg_rules         = {}
  tags                 = {}

  ec2_security_group = {
    web = {
      security_group_name = "api-sg"
      description         = "API"
      env                 = "dev"
    }
  }

  ec2_instance = {
    api = {
      create_yn                   = "true"
      ami_type                    = "offer"
      instance_type               = "t3.micro"
      subnet_type                 = "private"
      availability_zones          = "ap-northeast-2a"
      associate_public_ip_address = false
      disable_api_termination     = false
      instance_name               = "api"
      security_group_name         = "api-sg"
      env                         = "dev"
      root_block_device           = {}
      owners                      = "amazon"
      filter                      = []
    }
  }
}

run "instance_uses_group_name_not_map_key" {
  command = plan

  assert {
    condition     = aws_instance.ec2["api"].vpc_security_group_ids == toset([aws_security_group.ec2_security_group["web"].id])
    error_message = "인스턴스의 security_group_name과 같은 이름의 보안 그룹을 연결해야 합니다."
  }

  assert {
    condition     = aws_instance.ec2["api"].subnet_id == "subnet-00000000000000002"
    error_message = "인스턴스가 요청한 가용 영역의 서브넷에 배치되어야 합니다."
  }
}

run "reject_unregistered_zone" {
  command = plan

  variables {
    availability_zones = ["ap-northeast-2b", "ap-northeast-2c"]
  }

  expect_failures = [var.ec2_instance]
}

run "keyed_and_legacy_security_group_addresses" {
  command = plan

  variables {
    ec2_sg_rules = {
      inbound = {
        type               = "ingress"
        description        = "API"
        security_group_key = "web"
        from_port          = 443
        to_port            = 443
        ip_protocol        = "tcp"
        cidr_ipv4          = ["10.10.0.0/24"]
        referenced_security_group_ids = {
          app  = "sg-00000000000000002"
          jobs = "sg-00000000000000003"
        }
      }
      outbound = {
        type                         = "egress"
        description                  = "Legacy"
        security_group_key           = "web"
        from_port                    = 443
        to_port                      = 443
        ip_protocol                  = "tcp"
        referenced_security_group_id = ["sg-00000000000000004"]
      }
    }
  }

  assert {
    condition = (
      aws_vpc_security_group_ingress_rule.ec2_sg_ingress_rules["inbound/sg/app"].referenced_security_group_id ==
      "sg-00000000000000002" &&
      aws_vpc_security_group_ingress_rule.ec2_sg_ingress_rules["inbound/sg/jobs"].referenced_security_group_id ==
      "sg-00000000000000003" &&
      aws_vpc_security_group_ingress_rule.ec2_sg_ingress_rules["inbound__10.10.0.0_24"].cidr_ipv4 == "10.10.0.0/24" &&
      contains(keys(aws_vpc_security_group_egress_rule.ec2_sg_egress_rules), "outbound__sg-00000000000000004")
    )
    error_message = "논리 키와 기존 CIDR, 고정 ID 주소가 모두 유지되어야 합니다."
  }
}

run "reject_mixed_security_group_inputs" {
  command = plan

  variables {
    ec2_sg_rules = {
      inbound = {
        type                          = "ingress"
        description                   = "API"
        security_group_key            = "web"
        from_port                     = 443
        to_port                       = 443
        ip_protocol                   = "tcp"
        referenced_security_group_id  = ["sg-00000000000000002"]
        referenced_security_group_ids = { app = "sg-00000000000000003" }
      }
    }
  }

  expect_failures = [var.ec2_sg_rules]
}

run "reject_duplicate_security_group_references" {
  command = plan

  variables {
    ec2_sg_rules = {
      outbound = {
        type               = "egress"
        description        = "API"
        security_group_key = "web"
        from_port          = 443
        to_port            = 443
        ip_protocol        = "tcp"
        referenced_security_group_ids = {
          api  = "sg-00000000000000002"
          jobs = "sg-00000000000000002"
        }
      }
    }
  }

  expect_failures = [var.ec2_sg_rules]
}
