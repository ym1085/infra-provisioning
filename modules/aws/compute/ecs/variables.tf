# 네트워크 설정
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
}

variable "ecs_service" {
  description = "서비스 키별 설정. cluster_key는 같은 환경의 ecs_cluster 키를 지정한다."
  type = map(object({
    subnets                       = string
    launch_type                   = string # ECS Launch Type ( EC2 or Fargate )
    cluster_key                   = string
    service_name                  = string # ECS 서비스 도메인명
    desired_count                 = number # ECS 서비스 Task 개수
    container_name                = string # ECS Container Name
    container_port                = number # ALB Listen Container Port
    task_definition_key           = string
    env                           = string
    health_check_grace_period_sec = number # 헬스 체크 그레이스 기간
    assign_public_ip              = bool   # 퍼블릭 IP 지정 여부
    target_group_key              = string
    security_group_key            = string
    deployment_circuit_breaker    = bool
  }))

  validation {
    condition = alltrue([
      for service in values(var.ecs_service) :
      try(var.ecs_cluster[service.cluster_key].env == service.env, false) &&
      try(var.ecs_task_definitions[service.task_definition_key].env == service.env, false)
    ])
    error_message = "서비스는 같은 환경의 클러스터와 태스크 정의를 사용해야 합니다."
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
