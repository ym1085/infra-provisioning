########################################
# 공통 태그 설정
########################################
tags = {
  ManagedBy = "terraform"
}

########################################
# VPC 설정
########################################
vpc_cidr             = "10.76.0.0/16"
enable_dns_support   = true
enable_dns_hostnames = true

########################################
# 서브넷 설정
########################################
availability_zones = [
  "ap-northeast-2a",
  "ap-northeast-2c"
]
public_subnet_cidrs = [
  "10.76.0.0/24",
  "10.76.1.0/24"
]
private_subnet_cidrs = [
  "10.76.16.0/20",
  "10.76.32.0/20"
]

public_subnet_tags = {
  "kubernetes.io/role/elb" = "1"
}
private_subnet_tags = {
  "kubernetes.io/role/internal-elb" = "1"
}

########################################
# NAT Gateway 설정
########################################
nat_gateway_count = 1
