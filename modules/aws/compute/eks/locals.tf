locals {
  cluster_role_name = "${var.name}-cluster"
  node_role_name    = "${var.name}-node"
  cni_role_name     = "${var.name}-vpc-cni"

  node_policies = toset([
    "AmazonEKSWorkerNodePolicy",
    "AmazonEC2ContainerRegistryPullOnly",
  ])
}
