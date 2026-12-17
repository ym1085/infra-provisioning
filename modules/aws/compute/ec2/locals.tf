locals {
  # 기존 호출의 목록은 입력 경계에서만 사용하고 인스턴스 배치는 가용 영역으로 결정한다.
  subnet_ids_by_type = {
    public  = length(var.public_subnet_ids) == 0 ? {} : zipmap(var.availability_zones, var.public_subnet_ids)
    private = length(var.private_subnet_ids) == 0 ? {} : zipmap(var.availability_zones, var.private_subnet_ids)
  }

  # 인스턴스 입력은 보안 그룹 이름을 사용한다. 규칙은 기존 맵 키로 연결한다.
  security_group_ids_by_name = {
    for key, group in var.ec2_security_group :
    group.security_group_name => aws_security_group.ec2_security_group[key].id
  }

  # 기존 CIDR과 고정 ID의 주소는 유지하고, 새 참조에는 생성 전에도 알 수 있는 논리 키를 쓴다.
  security_group_rules = flatten([
    for key, rule in var.ec2_sg_rules : concat(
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

  ec2_sg_ingress_all = { for rule in local.security_group_rules : rule.key => rule if rule.type == "ingress" }
  ec2_sg_egress_all  = { for rule in local.security_group_rules : rule.key => rule if rule.type == "egress" }
}
