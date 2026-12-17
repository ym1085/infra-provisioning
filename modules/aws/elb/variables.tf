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
    name                             = string
    internal                         = bool
    load_balancer_type               = string
    enable_deletion_protection       = bool
    enable_cross_zone_load_balancing = bool
    idle_timeout                     = number
    security_group_key               = string
    env                              = string
  }))
}

variable "alb_listener" {
  description = "ALB Listener 설정"
  type = map(object({
    name              = string
    port              = number
    protocol          = string
    load_balancer_key = string

    default_action = object({
      type             = string
      target_group_key = optional(string)
      fixed_response = optional(object({
        content_type = optional(string)
        message_body = optional(string)
        status_code  = optional(string)
      }))
    })
    env = string
  }))

  validation {
    condition = alltrue([
      for listener in var.alb_listener : (
        listener.default_action.type == "forward" &&
        listener.default_action.fixed_response == null &&
        can(var.target_group[listener.default_action.target_group_key])
        ) || (
        listener.default_action.type == "fixed-response" &&
        listener.default_action.fixed_response != null &&
        listener.default_action.target_group_key == null
      )
    ])
    error_message = "기본 동작은 등록된 대상 그룹으로 전달하거나 고정 응답을 반환해야 합니다."
  }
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
}

variable "target_group" {
  description = "ALB 대상 그룹 설정"
  type = map(object({
    name        = string
    port        = number
    protocol    = string
    target_type = string
    env         = string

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
