locals {
  cidrs = jsondecode(file("${path.module}/../_common/cidrs.json"))

  # 서브넷 인덱스를 유지하려면 새 가용 영역을 목록 끝에 추가한다.
  zones = local.cidrs.zones
}

module "network" {
  source = "../../../../../modules/aws/network"

  project_name = local.project
  env          = local.env
  tags         = local.tags

  vpc_cidr             = local.cidrs.vpc
  enable_dns_support   = true
  enable_dns_hostnames = true

  availability_zones   = [for zone in local.zones : "ap-northeast-2${zone}"]
  public_subnets_cidr  = [for zone in local.zones : local.cidrs.subnets["public-${zone}"]]
  private_subnets_cidr = [for zone in local.zones : local.cidrs.subnets["private-${zone}"]]

  # 개발 노드의 이미지 다운로드와 AWS API 접근에 사용할 NAT 하나를 공유한다.
  enable_single_nat_gateway = true
  public_subnet_tags        = { "kubernetes.io/role/elb" = "1" }
  private_subnet_tags       = { "kubernetes.io/role/internal-elb" = "1" }
}
