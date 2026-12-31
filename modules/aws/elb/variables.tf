# 프로젝트
variable "project_name" {
  description = "자원 이름에 사용할 프로젝트명"
  type        = string
}

variable "env" {
  description = "자원 이름에 사용할 환경명"
  type        = string
}

# 네트워크 설정
variable "vpc_id" {
  description = "대상 그룹을 연결할 VPC ID"
  type        = string
}

variable "public_subnet_ids" {
  description = "퍼블릭 서브넷 대역 ID([subnet-xxxxxxxx, subnet-xxxxxxxx])"
  type        = list(string)
}

# 로드밸런서 설정
variable "alb" {
  description = "Application Load Balancer 설정"
  type = map(object({
    name                       = string
    internal                   = bool
    load_balancer_type         = string
    enable_deletion_protection = bool
    idle_timeout               = number
    security_group_key         = string
  }))
}

variable "alb_listener" {
  description = "ALB Listener 설정. HTTPS는 certificate_key와 ssl_policy가 필요하다."
  type = map(object({
    name              = string
    port              = number
    protocol          = string
    load_balancer_key = string

    certificate_key = optional(string)
    ssl_policy      = optional(string)

    default_action = object({
      type             = string
      target_group_key = optional(string)

      fixed_response = optional(object({
        content_type = string
        message_body = optional(string)
        status_code  = string
      }))

      redirect = optional(object({
        port        = string
        protocol    = string
        status_code = string
      }))
    })
  }))

  validation {
    condition = alltrue([
      for listener in var.alb_listener :
      contains(["forward", "fixed-response", "redirect"], listener.default_action.type)
    ])
    error_message = "기본 동작은 forward, fixed-response, redirect 중 하나로 지정하세요."
  }

  validation {
    condition = alltrue([
      for listener in var.alb_listener :
      (listener.default_action.type == "forward") == (listener.default_action.target_group_key != null) &&
      (listener.default_action.type == "fixed-response") == (listener.default_action.fixed_response != null) &&
      (listener.default_action.type == "redirect") == (listener.default_action.redirect != null)
    ])
    error_message = "기본 동작의 type에 맞는 설정 하나만 지정하세요."
  }

  validation {
    condition = alltrue([
      for listener in var.alb_listener :
      can(var.target_group[listener.default_action.target_group_key])
      if listener.default_action.type == "forward"
    ])
    error_message = "forward에는 등록된 대상 그룹 키를 지정하세요."
  }

  validation {
    condition = alltrue([
      for listener in var.alb_listener :
      contains(["HTTP", "HTTPS"], listener.protocol) &&
      (listener.protocol == "HTTPS") == (listener.certificate_key != null) &&
      (listener.protocol == "HTTPS") == (listener.ssl_policy != null)
    ])
    error_message = "HTTPS에는 인증서 키와 보안 정책을 모두 지정하고 HTTP에는 지정하지 마세요."
  }

  validation {
    condition = alltrue([
      for listener in var.alb_listener : contains(keys(var.certificate_arns), listener.certificate_key)
      if listener.certificate_key != null
    ])
    error_message = "certificate_key에는 등록된 인증서 키를 지정하세요."
  }
}

variable "certificate_arns" {
  description = "인증서 키별 ARN. 리스너의 certificate_key로 조회한다."
  type        = map(string)
  default     = {}
  nullable    = false
}

variable "alb_listener_rule" {
  description = "ALB 리스너의 요청 조건과 전달 규칙"
  type = map(object({
    type             = string
    path             = list(string)
    listener_key     = string
    target_group_key = string
    priority         = number
  }))

  validation {
    condition = (
      length(distinct([for rule in var.alb_listener_rule : "${rule.listener_key}/${rule.priority}"])) ==
      length(var.alb_listener_rule)
    )
    error_message = "같은 리스너의 규칙에는 서로 다른 priority를 지정하세요."
  }
}

# 도메인 연결
variable "alb_domain" {
  description = "도메인 키별 주소와 연결할 로드 밸런서. Route 53에서 관리하는 도메인만 지정한다."
  type = map(object({
    domain_name       = string
    zone_key          = string
    load_balancer_key = string
  }))
  default  = {}
  nullable = false

  validation {
    condition = alltrue([
      for domain in var.alb_domain :
      contains(keys(var.route_zone_ids), domain.zone_key) && contains(keys(var.alb), domain.load_balancer_key)
    ])
    error_message = "도메인에는 등록된 영역 키와 로드 밸런서 키를 지정하세요."
  }
}

variable "route_zone_ids" {
  description = "영역 키별 Route 53 영역 ID. 도메인의 zone_key로 조회한다."
  type        = map(string)
  default     = {}
  nullable    = false
}

variable "target_group" {
  description = "ALB 대상 그룹 설정"
  type = map(object({
    name        = string
    port        = number
    protocol    = string
    target_type = string

    health_check = object({
      path                = string
      enabled             = bool
      healthy_threshold   = number
      interval            = number
      port                = number
      protocol            = string
      timeout             = number
      unhealthy_threshold = number
    })
  }))
}

# 공통 태그 설정
variable "tags" {
  description = "공통 태그 설정"
  type        = map(string)
}

variable "security_group_ids" {
  description = "보안 그룹 모듈에서 전달한 그룹 키별 ID"
  type        = map(string)
  nullable    = false
}
