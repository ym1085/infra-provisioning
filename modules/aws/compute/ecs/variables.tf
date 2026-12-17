# 프로젝트 기본 설정
variable "project_name" {
  description = "프로젝트 이름 설정"
  type        = string
}

variable "aws_region" {
  description = "기존 호출과의 호환용 입력. 배포 리전은 AWS provider에서 지정한다."
  type        = string
  default     = null
}

variable "availability_zones" {
  description = "가용 영역 설정"
  type        = list(string)
}

variable "aws_account" {
  description = "AWS 계정 ID 설정"
  type        = string
}

variable "env" {
  description = "기존 호출과의 호환용 입력. 환경은 각 리소스의 env에서 지정한다."
  type        = string
  default     = null
}

# 네트워크 설정
variable "vpc_id" {
  description = "VPC ID 설정"
  type        = string
}

variable "public_subnets_cidr" {
  description = "퍼블릭 서브넷 설정"
  type        = list(string)
}

variable "private_subnets_cidr" {
  description = "프라이빗 서브넷 설정"
  type        = list(string)
}

variable "public_subnet_ids" {
  description = "퍼블릭 서브넷 대역 ID([subnet-xxxxxxxx, subnet-xxxxxxxx])"
  type        = list(string)
}

variable "private_subnet_ids" {
  description = "프라이빗 서브넷 대역 ID([subnet-xxxxxxxx, subnet-xxxxxxxx])"
  type        = list(string)
}

# ECS 서비스 설정
variable "ecs_cluster" {
  description = "클러스터 키별 AWS 이름과 환경. 서비스는 이 맵의 키로 연결한다."
  type = map(object({
    cluster_name = string
    env          = string
  }))
}

variable "ecs_security_group" {
  description = "ECS 보안그룹 설정"
  type = map(object({
    security_group_name = string
    description         = string
    env                 = string
  }))
}

variable "ecs_sg_rules" {
  description = "ECS 보안그룹 규칙"
  type = map(object({
    type                          = string
    description                   = string
    security_group_key            = string
    from_port                     = number
    to_port                       = number
    ip_protocol                   = string
    cidr_ipv4                     = optional(list(string), [])
    referenced_security_group_id  = optional(list(string))
    referenced_security_group_ids = optional(map(string), {})
  }))

  validation {
    condition = alltrue([
      for rule in values(var.ecs_sg_rules) :
      rule.referenced_security_group_id == null || length(rule.referenced_security_group_ids) == 0
    ])
    error_message = "한 규칙에서 referenced_security_group_ids 맵과 기존 referenced_security_group_id 목록을 함께 쓸 수 없습니다."
  }

  validation {
    condition = alltrue([
      for rule in values(var.ecs_sg_rules) :
      length(distinct(values(rule.referenced_security_group_ids))) == length(rule.referenced_security_group_ids) &&
      alltrue([
        for peer, id in rule.referenced_security_group_ids :
        can(regex("^[a-zA-Z0-9_-]+$", peer)) && try(trimspace(id) != "", false)
      ])
    ])
    error_message = "참조 키에는 영문, 숫자, 하이픈과 밑줄만 사용하고, 비어 있거나 중복된 보안 그룹 ID는 제거하세요."
  }
}

variable "ecs_task_role_arn" {
  description = "security module에서 생성된 role arn을 참조"
  type        = string
}

variable "ecs_task_exec_role_arn" {
  description = "security module에서 생성된 role arn을 참조"
  type        = string
}

variable "ecs_task_definitions" {
  description = "ECS Task Definition 설정"
  type = map(object({
    name                                    = string
    task_role                               = string
    task_exec_role                          = string
    network_mode                            = string
    launch_type                             = string
    task_total_cpu                          = string
    task_total_memory                       = string
    runtime_platform_oprating_system_family = string
    runtime_platform_cpu_architecture       = string
    task_family                             = string
    env                                     = string
    volume = object({
      name = string
    })
    ephemeral_storage = number
    containers = list(object({
      name          = string
      image         = string
      version       = string
      cpu           = number
      memory        = number
      port          = number
      protocol      = string
      essential     = bool
      env_variables = map(string)
      mount_points = list(object({
        sourceVolume  = string
        containerPath = string
        readOnly      = bool
      }))
      health_check = object({
        command  = string
        interval = number
        timeout  = number
        retries  = number
      })
      env = string
    }))
  }))
}

variable "ecs_service" {
  description = "서비스 키별 설정. cluster_key는 같은 환경의 ecs_cluster 키를 지정한다."
  type = map(object({
    subnets                       = string
    launch_type                   = string # ECS Launch Type ( EC2 or Fargate )
    service_role                  = string # ECS Service Role
    deployment_controller         = string
    cluster_key                   = string
    service_name                  = string # ECS 서비스 도메인명
    desired_count                 = number # ECS 서비스 Task 개수
    container_name                = string # ECS Container Name
    container_port                = number # ALB Listen Container Port
    task_definitions              = string
    env                           = string
    health_check_grace_period_sec = number # 헬스 체크 그레이스 기간
    assign_public_ip              = bool   # 퍼블릭 IP 지정 여부
    target_group_arn              = string
    security_group_name           = string
    deployment_circuit_breaker    = bool
  }))

  validation {
    condition = alltrue([
      for service in values(var.ecs_service) :
      try(var.ecs_cluster[service.cluster_key].env == service.env, false)
    ])
    error_message = "각 ECS 서비스의 cluster_key는 같은 환경의 ecs_cluster 키여야 합니다."
  }
}

variable "ecs_appautoscaling_target" {
  description = "ECS Auto Scaling Target 설정"
  type = map(object({
    min_capacity       = number # 최소 Task 2개가 항상 실행되도록 설정
    max_capacity       = number # 최대 Task 6개까지 증가 할 수 있도록 설정
    resource_id        = string # AG를 적용할 대상 리소스 지정, 여기서는 ECS 서비스 ARN 형식의 일부 기재
    scalable_dimension = string # 조정할 수 있는 AWS 리소스의 특정 속성을 지정하는 필드
    service_namespace  = string
    cluster_name       = string # AG가 어떤 ecs cluster에 매핑되는지 ecs cluster의 이름 지정
    service_name       = string # AG가 어떤 ecs service에 매핑되는지 ecs service의 이름 지정
  }))
}

variable "ecs_appautoscaling_target_policy" {
  description = "ECS Auto Scaling Target Policy 설정"
  type = map(object({
    scale_out = object({
      name        = string
      policy_type = string
      step_scaling_policy_conf = object({
        adjustment_type         = string
        cooldown                = number
        metric_aggregation_type = string
        step_adjustment = map(object({
          metric_interval_lower_bound = number
          metric_interval_upper_bound = optional(number)
          scaling_adjustment          = number
        }))
      })
    })
  }))
}

variable "ecs_cpu_scale_out_alert" {
  description = "ECS 서비스의 CPU 사용률 기반 확장 경보 설정"
  type = map(object({
    alarm_name          = string
    comparison_operator = string
    evaluation_periods  = string
    metric_name         = string
    namespace           = string
    period              = string
    statistic           = string
    threshold           = string
    dimensions = object({
      cluster_name = string
      service_name = string
    })
    env = string
  }))
}

# 로드밸런서 설정
variable "alb_tg_arn" {
  description = "ECS 서비스에 연결할 ALB 대상 그룹 ARN"
  type        = map(string)
}

variable "alb_listener_arn" {
  description = "ECS 서비스에 연결할 ALB 리스너 ARN"
  type        = map(string)
}

# 공통 태그 설정
variable "tags" {
  description = "공통 태그 설정"
  type        = map(string)
}
