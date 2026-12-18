module "network" {
  source = "../../../../../modules/aws/network"

  project_name = var.project_name
  env          = var.env
  tags = merge(var.tags, {
    Project     = var.project_name
    Environment = var.env
  })

  vpc_cidr             = var.vpc_cidr
  enable_dns_support   = var.enable_dns_support
  enable_dns_hostnames = var.enable_dns_hostnames

  # 목록 위치는 CIDR 연결에만 쓰고 서브넷 주소는 가용 영역명으로 유지한다.
  subnets = {
    for index, zone in var.availability_zones : zone => {
      availability_zone = zone
      public_cidr       = var.public_subnet_cidrs[index]
      private_cidr      = var.private_subnet_cidrs[index]
      name_suffix       = zone
    }
  }

  public_subnet_tags  = var.public_subnet_tags
  private_subnet_tags = var.private_subnet_tags

  nat_gateway_zone = var.nat_gateway_count == 1 ? var.availability_zones[0] : null
}
