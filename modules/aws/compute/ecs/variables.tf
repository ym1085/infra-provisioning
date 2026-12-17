# 네트워크 설정
variable "public_subnet_ids" {
  description = "퍼블릭 서브넷 ID 목록"
  type        = list(string)
}

variable "private_subnet_ids" {
  description = "프라이빗 서브넷 ID 목록"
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

variable "ecs_task_role_arn" {
  description = "컨테이너가 AWS API를 호출할 때 사용하는 태스크 역할 ARN"
  type        = string
}

variable "ecs_task_exec_role_arn" {
  description = "이미지 가져오기와 로그 전송에 사용할 태스크 실행 역할 ARN"
  type        = string
}

variable "ecs_task_definitions" {
  description = "ECS Task Definition 설정"
  type = map(object({
    network_mode            = string
    launch_type             = string
    task_total_cpu          = string
    task_total_memory       = string
    operating_system_family = string
    cpu_architecture        = string
    task_family             = string
    env                     = string

    volume = object({
      name = string
    })

    ephemeral_storage = number

    containers = list(object({
      name      = string
      image     = string
      version   = string
      cpu       = number
      memory    = number
      port      = number
      protocol  = string
      essential = bool

      environment = list(object({
        name  = string
        value = string
      }))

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

  validation {
    condition = alltrue([
      for task in var.ecs_task_definitions :
      alltrue([for container in task.containers : container.env == task.env])
    ])
    error_message = "컨테이너 환경은 태스크 환경과 일치해야 합니다."
  }
}

variable "ecs_service" {
  description = "서비스 키별 설정. cluster_key는 같은 환경의 ecs_cluster 키를 지정한다."
  type = map(object({
    service_name        = string
    env                 = string
    cluster_key         = string
    task_definition_key = string
    launch_type         = string
    desired_count       = number

    subnets            = string
    assign_public_ip   = bool
    security_group_key = string

    target_group_key = string
    container_name   = string
    container_port   = number

    health_check_grace_period_sec = number
    deployment_circuit_breaker    = bool
  }))

  validation {
    condition = alltrue([
      for service in values(var.ecs_service) :
      contains(["public", "private"], service.subnets) &&
      try(var.ecs_cluster[service.cluster_key].env == service.env, false) &&
      try(var.ecs_task_definitions[service.task_definition_key].env == service.env, false)
    ])
    error_message = "서브넷 유형과 클러스터, 태스크 정의의 환경을 확인하세요."
  }
}

variable "ecs_appautoscaling_target" {
  description = "서비스별 태스크 수 조정 범위와 대상 식별자"
  type = map(object({
    min_capacity = number
    max_capacity = number

    resource_id        = string
    scalable_dimension = string
    service_namespace  = string

    cluster_name = string
    service_name = string
  }))
}

variable "ecs_appautoscaling_target_policy" {
  description = "확장 대상 키별 단계 조정 정책과 대기 시간"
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
