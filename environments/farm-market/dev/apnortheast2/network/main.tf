module "network" {
  source = "../../../../../modules/aws/network"

  project_name = var.project_name
  env          = var.env
  tags         = local.tags

  vpc_cidr             = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  availability_zones   = [for zone in var.zones : "ap-northeast-2${zone}"]
  public_subnets_cidr  = [for zone in var.zones : var.subnets["public-${zone}"]]
  private_subnets_cidr = [for zone in var.zones : var.subnets["private-${zone}"]]

  enable_single_nat_gateway = var.enable_single_nat_gateway
  public_subnet_tags        = { "kubernetes.io/role/elb" = "1" }
  private_subnet_tags       = { "kubernetes.io/role/internal-elb" = "1" }
}
