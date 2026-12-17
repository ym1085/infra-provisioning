variable "vpc_id" {
  description = "보안 그룹을 배치할 VPC ID"
  type        = string
  nullable    = false
}

variable "security_groups" {
  description = "그룹 키별 AWS 이름과 용도"
  type = map(object({
    name        = string
    description = string
  }))
  nullable = false

  validation {
    condition     = length(distinct([for group in var.security_groups : lower(group.name)])) == length(var.security_groups)
    error_message = "같은 VPC에서 그룹 이름은 대소문자와 관계없이 고유해야 합니다."
  }
}

variable "rules" {
  description = "규칙 키 하나에 IPv4 대역, 그룹 키, 외부 그룹 ID 중 하나를 지정한다."
  type = map(object({
    security_group_key = string
    direction          = string
    description        = string
    ip_protocol        = string
    from_port          = optional(number)
    to_port            = optional(number)

    cidr_ipv4              = optional(string)
    peer_group_key         = optional(string)
    peer_security_group_id = optional(string)
  }))
  default  = {}
  nullable = false

  validation {
    condition = alltrue([
      for rule in var.rules :
      contains(["ingress", "egress"], rule.direction) &&
      contains(keys(var.security_groups), rule.security_group_key) &&
      (rule.peer_group_key == null ? true : contains(keys(var.security_groups), rule.peer_group_key))
    ])
    error_message = "규칙 방향과 대상 그룹, 참조 그룹의 키를 확인하세요."
  }

  validation {
    condition = alltrue([
      for rule in var.rules :
      length(concat(rule.cidr_ipv4[*], rule.peer_group_key[*], rule.peer_security_group_id[*])) == 1 &&
      (rule.cidr_ipv4 == null || can(cidrnetmask(rule.cidr_ipv4))) &&
      (rule.peer_security_group_id == null || can(regex("^sg-([0-9a-f]{8}|[0-9a-f]{17})$", rule.peer_security_group_id)))
    ])
    error_message = "유효한 IPv4 CIDR, 그룹 키, 외부 보안 그룹 ID 중 하나만 지정하세요."
  }

  validation {
    condition = alltrue([
      for rule in var.rules :
      !contains(["tcp", "udp", "6", "17"], lower(rule.ip_protocol)) || try(
        0 <= rule.from_port && rule.from_port <= rule.to_port && rule.to_port <= 65535 &&
        floor(rule.from_port) == rule.from_port && floor(rule.to_port) == rule.to_port,
        false
      )
    ])
    error_message = "TCP와 UDP 포트는 0부터 65535 사이 정수로 시작 포트와 종료 포트를 순서대로 지정하세요."
  }
}

variable "tags" {
  description = "그룹과 규칙에 적용할 공통 태그"
  type        = map(string)
  default     = {}
}
