mock_provider "aws" {
  override_during = plan

  mock_data "aws_ami" {
    defaults = {
      id = "ami-00000000000000001"
    }
  }
}

variables {
  availability_zones   = ["ap-northeast-2c", "ap-northeast-2a"]
  public_subnet_ids    = []
  private_subnet_ids   = ["subnet-00000000000000001", "subnet-00000000000000002"]
  iam_instance_profile = {}
  tags                 = {}

  security_group_ids = { web = "sg-00000000000000001" }

  ec2_instance = {
    api = {
      enabled                     = true
      ami_type                    = "offer"
      instance_type               = "t3.micro"
      subnet_type                 = "private"
      availability_zone           = "ap-northeast-2a"
      associate_public_ip_address = false
      disable_api_termination     = false
      instance_name               = "api"
      security_group_key          = "web"
      env                         = "dev"
      root_block_device           = {}
      owners                      = "amazon"
      filter                      = []
    }
  }
}

run "instance_uses_group_key" {
  command = plan

  assert {
    condition     = aws_instance.this["api"].vpc_security_group_ids == toset([var.security_group_ids["web"]])
    error_message = "인스턴스의 security_group_key에 해당하는 보안 그룹을 연결해야 합니다."
  }

  assert {
    condition     = aws_instance.this["api"].subnet_id == "subnet-00000000000000002"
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

run "disabled_instances_skip_ami_lookup" {
  command = plan

  variables {
    ec2_instance = { api = merge(var.ec2_instance.api, { enabled = false }) }
  }

  assert {
    condition     = length(aws_instance.this) == 0 && length(data.aws_ami.amazon_ami) == 0
    error_message = "사용하지 않는 인스턴스의 AMI를 조회하지 않아야 합니다."
  }
}

run "reject_incomplete_subnets" {
  command = plan

  variables {
    public_subnet_ids = ["subnet-00000000000000003"]
  }

  expect_failures = [var.public_subnet_ids]
}
