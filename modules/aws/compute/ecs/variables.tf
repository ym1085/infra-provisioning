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
variable "public_subnet_ids" {
  description = "퍼블릭 서브넷 ID 목록"
  type        = list(string)
}

variable "private_subnet_ids" {
  description = "프라이빗 서브넷 ID 목록"
  type        = list(string)
}

# 다른 모듈에서 받는 값
variable "task_role_arns" {
  description = "역할 키별 태스크 역할 ARN. 컨테이너가 AWS API를 호출할 때 사용한다."
  type        = map(string)
}

variable "execution_role_arns" {
  description = "역할 키별 실행 역할 ARN. 이미지와 비밀값을 가져오고 로그를 보낼 때 사용한다."
  type        = map(string)
}

variable "repository_urls" {
  description = "저장소 키별 ECR 이미지 주소"
  type        = map(string)
}

variable "log_group_names" {
  description = "로그 그룹 키별 CloudWatch 로그 그룹 이름"
  type        = map(string)
}

variable "secret_value_arns" {
  description = "비밀값 키별 주입 ARN. JSON 비밀값은 `ARN:JSON키::` 형식으로 한 항목만 가리킨다."
  type        = map(string)
  default     = {}
  nullable    = false
}

# ECS 서비스 설정
variable "ecs_cluster" {
  description = "클러스터 키별 용도 이름. 서비스는 이 맵의 키로 연결한다."
  type = map(object({
    cluster_name = string
  }))
}

variable "ecs_task_definitions" {
  description = "ECS Task Definition 설정. containers의 키를 컨테이너 이름으로 사용한다."
  type = map(object({
    network_mode            = string
    launch_type             = string
    task_total_cpu          = string
    task_total_memory       = string
    operating_system_family = string
    cpu_architecture        = string
    task_family             = string

    task_role_key      = string
    execution_role_key = string

    volumes = optional(set(string), [])

    # 21GiB부터 지정한다. 생략하면 Fargate 기본값인 20GiB를 쓴다.
    ephemeral_storage = optional(number)

    containers = map(object({
      repository_key = string
      version        = string
      cpu            = number
      memory         = number
      port           = number
      protocol       = string
      essential      = bool

      environment = list(object({
        name  = string
        value = string
      }))

      # 환경 변수 이름별 secret_value_arns 키
      secret_keys   = optional(map(string), {})
      log_group_key = string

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
    }))
  }))

  validation {
    condition = alltrue([
      for task in var.ecs_task_definitions :
      contains(keys(var.task_role_arns), task.task_role_key) &&
      contains(keys(var.execution_role_arns), task.execution_role_key)
    ])
    error_message = "태스크 역할과 실행 역할에는 등록된 역할 키를 지정하세요."
  }

  validation {
    condition = alltrue([
      for task in var.ecs_task_definitions : alltrue([
        for container in task.containers :
        contains(keys(var.repository_urls), container.repository_key) &&
        contains(keys(var.log_group_names), container.log_group_key) &&
        length(setsubtract(values(container.secret_keys), keys(var.secret_value_arns))) == 0
      ])
    ])
    error_message = "컨테이너에는 등록된 저장소, 로그 그룹, 비밀값 키를 지정하세요."
  }

  validation {
    condition = alltrue([
      for task in var.ecs_task_definitions : alltrue([
        for container in task.containers :
        length(setsubtract(container.mount_points[*].sourceVolume, task.volumes)) == 0
      ])
    ])
    error_message = "mount_points의 sourceVolume에는 volumes에 적은 이름을 지정하세요."
  }

  validation {
    condition     = alltrue([for task in var.ecs_task_definitions : task.network_mode == "awsvpc"])
    error_message = "서비스가 서브넷과 보안 그룹을 사용하므로 network_mode는 awsvpc로 지정하세요."
  }
}

variable "ecs_service" {
  description = "서비스 키별 설정. autoscaling을 생략하면 태스크 수를 자동으로 조정하지 않는다."
  type = map(object({
    service_name        = string
    cluster_key         = string
    task_definition_key = string
    desired_count       = number

    subnets            = string
    assign_public_ip   = bool
    security_group_key = string

    # 로드 밸런서에 연결하는 서비스에만 지정한다.
    target_group_key              = optional(string)
    container_key                 = optional(string)
    health_check_grace_period_sec = optional(number)

    deployment_circuit_breaker = bool

    autoscaling = optional(object({
      min_capacity       = number
      max_capacity       = number
      cpu_target_percent = number
    }))
  }))

  validation {
    condition = alltrue([
      for service in values(var.ecs_service) :
      contains(["public", "private"], service.subnets) &&
      contains(keys(var.ecs_cluster), service.cluster_key) &&
      contains(keys(var.ecs_task_definitions), service.task_definition_key)
    ])
    error_message = "서브넷 유형과 클러스터 키, 태스크 정의 키를 확인하세요."
  }

  validation {
    condition = alltrue([
      for service in values(var.ecs_service) :
      contains(keys(var.alb_tg_arn), service.target_group_key) &&
      try(var.ecs_task_definitions[service.task_definition_key].containers[service.container_key].port > 0, false)
      if service.target_group_key != null
    ])
    error_message = "로드 밸런서에 연결하는 서비스에는 등록된 대상 그룹 키와 포트가 있는 컨테이너 키를 지정하세요."
  }

  validation {
    condition = alltrue([
      for service in values(var.ecs_service) :
      service.autoscaling.min_capacity <= service.autoscaling.max_capacity &&
      service.autoscaling.cpu_target_percent > 0 &&
      service.autoscaling.cpu_target_percent <= 100
      if service.autoscaling != null
    ])
    error_message = "자동 확장의 최소 수는 최대 수 이하, 목표 CPU는 0보다 크고 100 이하여야 합니다."
  }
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
