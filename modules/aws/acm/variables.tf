# 프로젝트
variable "project_name" {
  description = "자원 이름에 사용할 프로젝트명"
  type        = string
}

variable "env" {
  description = "자원 이름에 사용할 환경명"
  type        = string
}

# 인증서 설정
variable "acm_certificate" {
  description = "ACM 인증서 설정"
  type = map(object({
    mode                      = string
    domain_name               = string
    subject_alternative_names = optional(set(string), [])
    dns_validate              = bool

    # DNS로 검증할 때 레코드를 만들 영역의 route_zone_ids 키
    zone_key = optional(string)

    certificate_body  = optional(string)
    private_key       = optional(string)
    certificate_chain = optional(string)
  }))

  validation {
    condition     = alltrue([for item in var.acm_certificate : contains(["create", "import"], item.mode)])
    error_message = "mode는 create 또는 import로 지정하세요."
  }

  validation {
    condition = alltrue([
      for item in var.acm_certificate :
      try(contains(keys(var.route_zone_ids), item.zone_key), false)
      if item.mode == "create" && item.dns_validate
    ])
    error_message = "DNS로 검증하는 인증서에는 route_zone_ids에 등록된 zone_key를 지정하세요."
  }
}

# Route 53 설정
variable "validation_record_ttl" {
  description = "DNS 검증 레코드의 캐시 유지 시간(초)"
  type        = number

  validation {
    condition     = var.validation_record_ttl > 0 && floor(var.validation_record_ttl) == var.validation_record_ttl
    error_message = "검증 레코드 TTL은 양의 정수로 지정하세요."
  }
}

variable "route_zone_ids" {
  description = "Route53 Zone ID 맵 (key -> zone_id)"
  type        = map(string)
}

# 공통 태그 설정
variable "tags" {
  description = "공통 태그 설정"
  type        = map(string)
}
