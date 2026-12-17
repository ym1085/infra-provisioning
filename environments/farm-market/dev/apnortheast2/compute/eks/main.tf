module "eks" {
  source   = "../../../../../../modules/aws/compute/eks"
  for_each = var.clusters

  name               = each.value.name
  kubernetes_version = each.value.kubernetes_version
  node_groups        = each.value.node_groups
  admin_role_arn     = var.dev_eks_admin_role_arn
  tags               = local.tags

  vpc_id             = local.networks[each.value.network_key].vpc_id
  private_subnet_ids = values(local.networks[each.value.network_key].private_subnet_ids_by_zone)
  service_ipv4_cidr  = each.value.service_ipv4_cidr
}
