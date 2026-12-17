#---------------------------------------
# 명시한 운영자 역할의 클러스터 접근 등록
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_access_entry
#---------------------------------------
resource "aws_eks_access_entry" "admin" {
  cluster_name  = aws_eks_cluster.this.name
  principal_arn = var.admin_role_arn
  type          = "STANDARD"

  tags = merge(var.tags, { Name = "${var.name}-admin" })
}

#---------------------------------------
# 등록한 운영자에게 이 클러스터의 관리 권한 부여
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_access_policy_association
#---------------------------------------
resource "aws_eks_access_policy_association" "admin" {
  cluster_name  = aws_eks_access_entry.admin.cluster_name
  principal_arn = aws_eks_access_entry.admin.principal_arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"

  access_scope {
    type = "cluster"
  }
}

#---------------------------------------
# 관리 호스트에 연결할 Kubernetes API 접근 전용 보안 그룹
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group
#---------------------------------------
resource "aws_security_group" "admin" {
  name        = "${var.name}-api-client"
  description = "Private Kubernetes API client"
  vpc_id      = var.vpc_id

  tags = merge(var.tags, { Name = "${var.name}-api-client" })
}

#---------------------------------------
# 관리 호스트에서 클러스터 보안 그룹으로 향하는 HTTPS
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_egress_rule
#---------------------------------------
resource "aws_vpc_security_group_egress_rule" "admin_to_api" {
  security_group_id            = aws_security_group.admin.id
  referenced_security_group_id = aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443

  tags = merge(var.tags, { Name = "${var.name}-admin-to-api" })
}

#---------------------------------------
# 클러스터 보안 그룹에서 관리 호스트의 HTTPS 요청 허용
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_ingress_rule
#---------------------------------------
resource "aws_vpc_security_group_ingress_rule" "api_from_admin" {
  security_group_id            = aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
  referenced_security_group_id = aws_security_group.admin.id
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443

  tags = merge(var.tags, { Name = "${var.name}-api-from-admin" })
}
