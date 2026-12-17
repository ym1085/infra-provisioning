locals {
  network = data.terraform_remote_state.network.outputs
}

module "eks" {
  source = "../../../../../../modules/aws/compute/eks"

  name               = "${var.project_name}-${var.env}"
  kubernetes_version = var.kubernetes_version
  admin_role_arn     = var.dev_eks_admin_role_arn
  tags               = local.tags

  vpc_id             = local.network.vpc_id
  private_subnet_ids = local.network.private_subnet_ids
  service_ipv4_cidr  = var.service_ipv4_cidr
}
