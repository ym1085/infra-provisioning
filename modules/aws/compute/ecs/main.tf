#---------------------------------------
# ECS 서비스용 클러스터
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_cluster
#---------------------------------------
resource "aws_ecs_cluster" "this" {
  for_each = var.ecs_cluster

  name = local.cluster_names[each.key]

  lifecycle {
    create_before_destroy = true
  }

  tags = merge(var.tags, {
    Name = local.cluster_names[each.key]
  })
}

#---------------------------------------
# ECS 컨테이너와 실행 역할을 지정하는 태스크 정의
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_task_definition
#---------------------------------------
resource "aws_ecs_task_definition" "this" {
  for_each = var.ecs_task_definitions

  family                   = local.task_families[each.key]
  cpu                      = each.value.task_total_cpu
  memory                   = each.value.task_total_memory
  network_mode             = each.value.network_mode
  requires_compatibilities = [each.value.launch_type]

  container_definitions = jsonencode([
    for container_key, container in each.value.containers : {
      name      = container_key
      image     = "${var.repository_urls[container.repository_key]}:${container.version}"
      cpu       = container.cpu
      memory    = container.memory
      essential = container.essential

      portMappings = container.port != 0 ? [{
        containerPort = container.port
        hostPort      = container.port
        protocol      = container.protocol
      }] : []

      environment = container.environment
      mountPoints = container.mount_points

      secrets = [
        for name, secret_key in container.secret_keys : {
          name      = name
          valueFrom = var.secret_value_arns[secret_key]
        }
      ]

      logConfiguration = {
        logDriver = "awslogs"

        options = {
          awslogs-group         = var.log_group_names[container.log_group_key]
          awslogs-region        = data.aws_region.current.region
          awslogs-stream-prefix = container_key
        }
      }

      healthCheck = {
        command  = ["CMD-SHELL", container.health_check.command]
        interval = container.health_check.interval
        timeout  = container.health_check.timeout
        retries  = container.health_check.retries
      }
    }
  ])

  task_role_arn      = var.task_role_arns[each.value.task_role_key]
  execution_role_arn = var.execution_role_arns[each.value.execution_role_key]

  runtime_platform {
    operating_system_family = each.value.operating_system_family
    cpu_architecture        = each.value.cpu_architecture
  }

  dynamic "volume" {
    for_each = each.value.volumes

    content {
      name = volume.value
    }
  }

  dynamic "ephemeral_storage" {
    for_each = each.value.ephemeral_storage[*]

    content {
      size_in_gib = ephemeral_storage.value
    }
  }

  # 앱을 이전 버전으로 되돌릴 수 있도록 지난 태스크 정의를 지우지 않는다.
  skip_destroy = true

  tags = merge(var.tags, {
    Name = local.task_families[each.key]
  })
}

#---------------------------------------
# ECS 서비스와 로드 밸런서 연결
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_service
#---------------------------------------
resource "aws_ecs_service" "this" {
  for_each = var.ecs_service

  cluster     = aws_ecs_cluster.this[each.value.cluster_key].name
  name        = local.service_names[each.key]
  launch_type = var.ecs_task_definitions[each.value.task_definition_key].launch_type

  desired_count                     = each.value.desired_count
  health_check_grace_period_seconds = each.value.health_check_grace_period_sec
  task_definition                   = aws_ecs_task_definition.this[each.value.task_definition_key].arn

  network_configuration {
    subnets          = each.value.subnets == "public" ? var.public_subnet_ids : var.private_subnet_ids
    security_groups  = [var.security_group_ids[each.value.security_group_key]]
    assign_public_ip = each.value.assign_public_ip
  }

  dynamic "load_balancer" {
    for_each = each.value.target_group_key[*]

    content {
      target_group_arn = var.alb_tg_arn[load_balancer.value]
      container_name   = each.value.container_key
      container_port   = var.ecs_task_definitions[each.value.task_definition_key].containers[each.value.container_key].port
    }
  }

  # 블록을 생략하면 켜진 기능이 꺼지지 않으므로 끌 때도 값을 적는다.
  deployment_circuit_breaker {
    enable   = each.value.deployment_circuit_breaker
    rollback = each.value.deployment_circuit_breaker
  }

  # 앱 배포가 바꾼 버전과 자동 확장이 바꾼 서버 수를 Terraform이 되돌리지 않는다.
  # 로드 밸런서에 연결한 컨테이너의 키와 포트, launch_type을 바로 바꾸면 적용이 실패한다.
  # 서비스 이름과 클러스터를 바로 바꾸면 새 태스크가 준비되기 전에 옛 서비스가 지워진다.
  # 기존 태스크 정의는 두고 새 태스크 정의 키와 새 서비스 키를 추가해 연결을 옮긴 뒤 옛 키를 지운다.
  lifecycle {
    create_before_destroy = true
    ignore_changes        = [desired_count, task_definition]
  }

  tags = merge(var.tags, {
    Name = local.service_names[each.key]
  })
}

#---------------------------------------
# ECS 서비스의 태스크 수 조정 범위
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/appautoscaling_target
#---------------------------------------
resource "aws_appautoscaling_target" "this" {
  for_each = local.autoscaling_services

  min_capacity = each.value.autoscaling.min_capacity
  max_capacity = each.value.autoscaling.max_capacity

  resource_id        = "service/${aws_ecs_cluster.this[each.value.cluster_key].name}/${aws_ecs_service.this[each.key].name}"
  scalable_dimension = "ecs:service:DesiredCount"
  service_namespace  = "ecs"

  tags = merge(var.tags, {
    Name = local.service_names[each.key]
  })
}

#---------------------------------------
# 목표 CPU 사용률에 맞춰 태스크 수를 늘리고 줄이는 정책
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/appautoscaling_policy
#---------------------------------------
resource "aws_appautoscaling_policy" "this" {
  for_each = local.autoscaling_services

  name        = "${local.service_names[each.key]}-cpu"
  policy_type = "TargetTrackingScaling"

  resource_id        = aws_appautoscaling_target.this[each.key].resource_id
  scalable_dimension = aws_appautoscaling_target.this[each.key].scalable_dimension
  service_namespace  = aws_appautoscaling_target.this[each.key].service_namespace

  target_tracking_scaling_policy_configuration {
    target_value = each.value.autoscaling.cpu_target_percent

    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageCPUUtilization"
    }
  }
}
