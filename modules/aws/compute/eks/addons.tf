#---------------------------------------
# 노드 등록 전 배포할 네트워크 프록시와 Pod Identity 에이전트
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_addon
#---------------------------------------
resource "aws_eks_addon" "bootstrap" {
  for_each = toset(["kube-proxy", "eks-pod-identity-agent"])

  cluster_name = aws_eks_cluster.this.name
  addon_name   = each.key

  tags = merge(var.tags, { Name = "${var.name}-${each.key}" })
}

#---------------------------------------
# 전용 역할로 Pod IPv4 주소를 할당하는 VPC CNI
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_addon
#---------------------------------------
resource "aws_eks_addon" "vpc_cni" {
  cluster_name = aws_eks_cluster.this.name
  addon_name   = "vpc-cni"

  pod_identity_association {
    role_arn        = aws_iam_role.vpc_cni.arn
    service_account = "aws-node"
  }

  tags = merge(var.tags, { Name = "${var.name}-vpc-cni" })

  depends_on = [
    aws_eks_addon.bootstrap,
    aws_iam_role_policy_attachment.vpc_cni,
  ]
}

#---------------------------------------
# Pod를 실행할 노드가 준비된 뒤 설치하는 CoreDNS
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_addon
#---------------------------------------
resource "aws_eks_addon" "coredns" {
  cluster_name = aws_eks_cluster.this.name
  addon_name   = "coredns"

  tags = merge(var.tags, { Name = "${var.name}-coredns" })

  depends_on = [aws_eks_node_group.workers]
}
