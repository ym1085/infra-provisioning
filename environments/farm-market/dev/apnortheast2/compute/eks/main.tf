module "eks" {
  source   = "../../../../../../modules/aws/compute/eks"
  for_each = var.clusters

  name               = each.value.cluster_name
  kubernetes_version = each.value.kubernetes_version
  node_groups        = each.value.node_groups
  admin_role_arn     = var.dev_eks_admin_role_arn
  tags               = local.tags

  vpc_id             = local.network.vpc_id
  private_subnet_ids = local.network.private_subnet_ids
  service_ipv4_cidr  = each.value.service_ipv4_cidr
}
