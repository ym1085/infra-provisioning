module "network" {
  source   = "../../../../../modules/aws/network"
  for_each = var.networks

  project_name = each.value.primary ? var.project_name : "${var.project_name}-${each.key}"
  env          = var.env
  tags         = local.tags

  vpc_cidr             = each.value.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  subnets = {
    for zone, pair in each.value.subnets : zone => merge(pair, {
      availability_zone = "${var.aws_region}${zone}"
    })
  }

  nat_gateway_zone    = each.value.nat_gateway_zone
  public_subnet_tags  = { "kubernetes.io/role/elb" = "1" }
  private_subnet_tags = { "kubernetes.io/role/internal-elb" = "1" }
}
