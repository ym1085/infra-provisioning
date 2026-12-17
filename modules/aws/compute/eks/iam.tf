#---------------------------------------
# EKS 제어 영역의 서비스 역할
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role
#---------------------------------------
resource "aws_iam_role" "cluster" {
  name = local.cluster_role_name

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "eks.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })

  tags = merge(var.tags, { Name = local.cluster_role_name })
}

#---------------------------------------
# 제어 영역의 AWS 리소스 관리 권한
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment
#---------------------------------------
resource "aws_iam_role_policy_attachment" "cluster" {
  role       = aws_iam_role.cluster.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"
}

#---------------------------------------
# EC2 관리형 노드의 역할
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role
#---------------------------------------
resource "aws_iam_role" "node" {
  name = local.node_role_name

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })

  tags = merge(var.tags, { Name = local.node_role_name })
}

#---------------------------------------
# 노드 등록과 ECR 이미지 가져오기에 필요한 권한
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment
#---------------------------------------
resource "aws_iam_role_policy_attachment" "node" {
  for_each = local.node_policies

  role       = aws_iam_role.node.name
  policy_arn = "arn:aws:iam::aws:policy/${each.key}"
}

#---------------------------------------
# 이 클러스터의 aws-node 서비스 계정으로 제한한 Pod Identity 역할
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role
#---------------------------------------
resource "aws_iam_role" "vpc_cni" {
  name = local.cni_role_name

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "pods.eks.amazonaws.com" }
      Action    = ["sts:AssumeRole", "sts:TagSession"]
      Condition = {
        StringEquals = {
          "aws:RequestTag/eks-cluster-arn"            = aws_eks_cluster.this.arn
          "aws:RequestTag/kubernetes-namespace"       = "kube-system"
          "aws:RequestTag/kubernetes-service-account" = "aws-node"
        }
      }
    }]
  })

  tags = merge(var.tags, { Name = local.cni_role_name })
}

#---------------------------------------
# Pod 네트워크 인터페이스와 IPv4 주소 할당 권한
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment
#---------------------------------------
resource "aws_iam_role_policy_attachment" "vpc_cni" {
  role       = aws_iam_role.vpc_cni.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy"
}
