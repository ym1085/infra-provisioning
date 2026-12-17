locals {
  cidrs   = jsondecode(file("${path.module}/../../_common/cidrs.json"))
  network = data.terraform_remote_state.network.outputs
}

module "eks" {
  source = "../../../../../../modules/aws/compute/eks"

  name               = "${local.project}-${local.env}"
  kubernetes_version = "1.36"
  admin_role_arn     = var.dev_eks_admin_role_arn
  tags               = local.tags

  vpc_id             = local.network.vpc_id
  private_subnet_ids = local.network.private_subnet_ids
  service_ipv4_cidr  = local.cidrs.service
}
