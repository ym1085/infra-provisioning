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

run "instance_uses_group_name_not_map_key" {
  command = plan

  variables {
    vpc_id               = "vpc-00000000000000001"
    availability_zones   = ["ap-northeast-2a"]
    public_subnet_ids    = ["subnet-00000000000000001"]
    private_subnet_ids   = ["subnet-00000000000000002"]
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

  assert {
    condition     = aws_instance.ec2["api"].vpc_security_group_ids == toset([aws_security_group.ec2_security_group["web"].id])
    error_message = "인스턴스의 security_group_name과 같은 이름의 보안 그룹을 연결해야 합니다."
  }
}
