locals {
  project_name = var.project_name
  env          = var.env

  # 기존 CIDR과 고정 ID의 주소는 유지하고, 새 참조에는 생성 전에도 알 수 있는 논리 키를 쓴다.
  security_group_rules = flatten([
    for key, rule in var.alb_sg_rules : concat(
      [for cidr in rule.cidr_ipv4 : merge(rule, {
        key                          = "${key}__${replace(cidr, "/", "_")}"
        cidr_ipv4                    = cidr
        referenced_security_group_id = null
      })],
      [for id in coalesce(rule.referenced_security_group_id, []) : merge(rule, {
        key                          = "${key}__${id}"
        cidr_ipv4                    = null
        referenced_security_group_id = id
      })],
      [for peer, id in rule.referenced_security_group_ids : merge(rule, {
        key                          = "${key}/sg/${peer}"
        cidr_ipv4                    = null
        referenced_security_group_id = id
      })]
    )
  ])

  alb_sg_ingress_all = { for rule in local.security_group_rules : rule.key => rule if rule.type == "ingress" }
  alb_sg_egress_all  = { for rule in local.security_group_rules : rule.key => rule if rule.type == "egress" }
}
