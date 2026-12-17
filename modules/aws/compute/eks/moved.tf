# 기존 배포 주소를 보존한다. Terraform 이전 주소에는 변수를 사용할 수 없다.
moved {
  from = aws_eks_node_group.workers
  to   = aws_eks_node_group.this
}

moved {
  from = aws_eks_access_entry.admin
  to   = aws_eks_access_entry.this
}

moved {
  from = aws_eks_access_policy_association.admin
  to   = aws_eks_access_policy_association.this
}

moved {
  from = aws_security_group.admin
  to   = aws_security_group.this
}

moved {
  from = aws_vpc_security_group_egress_rule.admin_to_api
  to   = aws_vpc_security_group_egress_rule.this
}

moved {
  from = aws_vpc_security_group_ingress_rule.api_from_admin
  to   = aws_vpc_security_group_ingress_rule.this
}
