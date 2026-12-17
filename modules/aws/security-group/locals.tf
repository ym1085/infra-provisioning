locals {
  security_group_ids = {
    for key, group in aws_security_group.this : key => group.id
  }

  # AWS가 ID를 발급하기 전에도 규칙의 주소는 입력 키로 정해진다.
  peer_ids = {
    for key, rule in var.rules : key => (
      rule.peer_group_key == null ? rule.peer_security_group_id : local.security_group_ids[rule.peer_group_key]
    )
  }

  ingress_rules = { for key, rule in var.rules : key => rule if rule.direction == "ingress" }
  egress_rules  = { for key, rule in var.rules : key => rule if rule.direction == "egress" }
}
