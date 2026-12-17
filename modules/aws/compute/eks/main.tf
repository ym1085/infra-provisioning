terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.48.0"
    }
  }
}

#---------------------------------------
# 프라이빗 EKS 제어 영역
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_cluster
#---------------------------------------
resource "aws_eks_cluster" "this" {
  name     = var.name
  role_arn = aws_iam_role.cluster.arn
  version  = var.kubernetes_version

  # VPC CNI와 DNS를 포함한 기본 구성 요소는 EKS 관리형 애드온으로 설치한다.
  bootstrap_self_managed_addons = false

  access_config {
    authentication_mode                         = "API"
    bootstrap_cluster_creator_admin_permissions = false
  }

  vpc_config {
    subnet_ids              = var.private_subnet_ids
    endpoint_private_access = true
    endpoint_public_access  = false
  }

  kubernetes_network_config {
    ip_family         = "ipv4"
    service_ipv4_cidr = var.service_ipv4_cidr
  }

  upgrade_policy {
    support_type = "STANDARD"
  }

  tags = merge(var.tags, { Name = var.name })

  depends_on = [aws_iam_role_policy_attachment.cluster]
}

#---------------------------------------
# 프라이빗 서브넷의 워크로드별 관리형 노드 그룹
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_node_group
#---------------------------------------
resource "aws_eks_node_group" "workers" {
  for_each = var.node_groups

  cluster_name    = aws_eks_cluster.this.name
  node_group_name = "${var.name}-${each.key}"
  node_role_arn   = aws_iam_role.node.arn
  subnet_ids      = var.private_subnet_ids
  version         = aws_eks_cluster.this.version

  ami_type       = each.value.ami_type
  capacity_type  = each.value.capacity_type
  instance_types = each.value.instance_types

  scaling_config {
    min_size     = each.value.min_size
    desired_size = each.value.desired_size
    max_size     = each.value.max_size
  }

  dynamic "taint" {
    for_each = each.value.taints

    content {
      key    = taint.key
      value  = taint.value.value
      effect = taint.value.effect
    }
  }

  tags = merge(var.tags, { Name = "${var.name}-${each.key}" })

  # 첫 노드가 등록될 때 CNI와 노드 권한을 사용할 수 있어야 한다.
  depends_on = [
    aws_iam_role_policy_attachment.node,
    aws_eks_addon.vpc_cni,
  ]
}
