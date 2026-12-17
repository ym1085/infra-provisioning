#---------------------------------------
# VPC 안에서 서비스별 보안 그룹 생성
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group
#---------------------------------------
resource "aws_security_group" "this" {
  for_each = var.security_groups

  name        = each.value.name
  description = each.value.description
  vpc_id      = var.vpc_id

  tags = merge(var.tags, { Name = each.value.name })
}

#---------------------------------------
# 서비스별 인바운드 허용 규칙
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_ingress_rule
#---------------------------------------
resource "aws_vpc_security_group_ingress_rule" "this" {
  for_each = local.ingress_rules

  security_group_id = local.security_group_ids[each.value.security_group_key]
  description       = each.value.description

  ip_protocol = each.value.ip_protocol
  from_port   = each.value.from_port
  to_port     = each.value.to_port

  cidr_ipv4                    = each.value.cidr_ipv4
  referenced_security_group_id = local.peer_ids[each.key]

  tags = var.tags
}

#---------------------------------------
# 서비스별 아웃바운드 허용 규칙
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_egress_rule
#---------------------------------------
resource "aws_vpc_security_group_egress_rule" "this" {
  for_each = local.egress_rules

  security_group_id = local.security_group_ids[each.value.security_group_key]
  description       = each.value.description

  ip_protocol = each.value.ip_protocol
  from_port   = each.value.from_port
  to_port     = each.value.to_port

  cidr_ipv4                    = each.value.cidr_ipv4
  referenced_security_group_id = local.peer_ids[each.key]

  tags = var.tags
}
