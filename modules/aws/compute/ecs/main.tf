#---------------------------------------
# ECS 태스크 보안 그룹
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group
#---------------------------------------
resource "aws_security_group" "ecs_security_group" {
  for_each = var.ecs_security_group

  name        = each.value.security_group_name
  description = each.value.description
  vpc_id      = var.vpc_id

  tags = merge(var.tags, {
    Name = "${each.value.security_group_name}-${each.value.env}"
  })
}

#---------------------------------------
# ECS 태스크 인바운드 규칙
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_ingress_rule
#---------------------------------------
resource "aws_vpc_security_group_ingress_rule" "ecs_security_group_ingress_rule" {
  for_each = local.ecs_sg_ingress_all

  description                  = each.value.description
  security_group_id            = aws_security_group.ecs_security_group[each.value.security_group_key].id
  from_port                    = each.value.from_port
  to_port                      = each.value.to_port
  ip_protocol                  = each.value.ip_protocol
  cidr_ipv4                    = each.value.cidr_ipv4
  referenced_security_group_id = each.value.referenced_security_group_id
}

#---------------------------------------
# ECS 태스크 아웃바운드 규칙
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_egress_rule
#---------------------------------------
resource "aws_vpc_security_group_egress_rule" "ecs_security_group_egress_rule" {
  for_each = local.ecs_sg_egress_all

  description                  = each.value.description
  security_group_id            = aws_security_group.ecs_security_group[each.value.security_group_key].id
  from_port                    = each.value.from_port
  to_port                      = each.value.to_port
  ip_protocol                  = each.value.ip_protocol
  cidr_ipv4                    = each.value.cidr_ipv4
  referenced_security_group_id = each.value.referenced_security_group_id
}

#---------------------------------------
# ECS 서비스용 클러스터
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_cluster
#---------------------------------------
resource "aws_ecs_cluster" "ecs_cluster" {
  for_each = var.ecs_cluster

  name = "${each.value.cluster_name}-${each.value.env}"

  lifecycle {
    create_before_destroy = true
  }

  tags = merge(var.tags, {
    Name = "${each.value.cluster_name}-${each.value.env}"
  })
}

#---------------------------------------
# ECS 컨테이너와 실행 역할을 지정하는 태스크 정의
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_task_definition
#---------------------------------------
resource "aws_ecs_task_definition" "ecs_task_definition" {
  for_each = var.ecs_task_definitions

  family                   = "${each.value.task_family}-${each.value.env}"
  cpu                      = each.value.task_total_cpu
  memory                   = each.value.task_total_memory
  network_mode             = each.value.network_mode
  requires_compatibilities = [each.value.launch_type] # EC2, FARATE

  # ECS Task Role & Task Exec Role 설정
  task_role_arn      = var.ecs_task_role_arn
  execution_role_arn = var.ecs_task_exec_role_arn

  runtime_platform {
    operating_system_family = each.value.runtime_platform_oprating_system_family
    cpu_architecture        = each.value.runtime_platform_cpu_architecture
  }

  lifecycle {
    ignore_changes = [container_definitions]
  }

  # task_definitions.tpl 파일에 있는 mountPoints 이름을 volume으로 사용
  # ECS Fargate의 경우 volume 사용이 불가능하여, bind mount(host path) 사용
  volume {
    name = each.value.volume.name
  }

  # ECS 임시 휘발성 볼륨 지정
  ephemeral_storage {
    size_in_gib = each.value.ephemeral_storage
  }

  # ECS Task Definition 파일을 읽어서
  container_definitions = jsonencode(local.task_definition_container_flat[each.key])

  tags = merge(var.tags, {
    Name = "${each.value.task_family}-${each.value.env}"
  })
}

#---------------------------------------
# ECS 서비스와 로드 밸런서 연결
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_service
#---------------------------------------
resource "aws_ecs_service" "ecs_service" {
  for_each = var.ecs_service

  cluster                           = aws_ecs_cluster.ecs_cluster[each.value.cluster_key].name
  name                              = "${each.value.service_name}-${each.value.env}"
  launch_type                       = each.value.launch_type
  desired_count                     = each.value.desired_count
  health_check_grace_period_seconds = each.value.health_check_grace_period_sec
  task_definition                   = aws_ecs_task_definition.ecs_task_definition[each.value.task_definitions].arn

  network_configuration {
    subnets          = each.value.subnets == "public" ? var.public_subnet_ids : var.private_subnet_ids
    security_groups  = [aws_security_group.ecs_security_group[each.value.security_group_name].id]
    assign_public_ip = each.value.assign_public_ip
  }

  load_balancer {
    target_group_arn = lookup(var.alb_tg_arn, each.value.target_group_arn, null)
    container_name   = "${each.value.container_name}-${each.value.env}"
    container_port   = each.value.container_port
  }

  dynamic "deployment_circuit_breaker" {
    for_each = each.value.deployment_circuit_breaker ? [1] : []
    content {
      enable   = true
      rollback = true
    }
  }

  # (ECS | CODE_DEPLOY | EXTERNAL)
  deployment_controller {
    type = each.value.deployment_controller
  }

  lifecycle {
    create_before_destroy = true
    ignore_changes        = [desired_count, load_balancer]
  }

  tags = merge(var.tags, {
    Name = "${each.value.service_name}-${each.value.env}"
  })
}

#---------------------------------------
# ECS 서비스의 태스크 수 조정 범위
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/appautoscaling_target
#---------------------------------------
resource "aws_appautoscaling_target" "ecs_target" {
  for_each = var.ecs_appautoscaling_target

  min_capacity       = each.value.min_capacity       # 최소 Task 2개가 항상 실행되도록 설정
  max_capacity       = each.value.max_capacity       # 최대 Task 6개까지 증가 할 수 있도록 설정
  resource_id        = each.value.resource_id        # AG를 적용할 대상 리소스 지정, 여기서는 ECS 서비스 ARN 형식의 일부 기재
  scalable_dimension = each.value.scalable_dimension # 조정할 수 있는 AWS 리소스의 특정 속성을 지정하는 필드
  service_namespace  = each.value.service_namespace  # ECS namespace 지정

  depends_on = [
    aws_ecs_service.ecs_service
  ]
}

#---------------------------------------
# ECS 태스크 단계별 확장 정책
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/appautoscaling_policy
#---------------------------------------
resource "aws_appautoscaling_policy" "ecs_policy_scale_out" {
  for_each = var.ecs_appautoscaling_target_policy

  name               = each.value.scale_out.name
  policy_type        = each.value.scale_out.policy_type
  resource_id        = aws_appautoscaling_target.ecs_target[each.key].resource_id
  scalable_dimension = aws_appautoscaling_target.ecs_target[each.key].scalable_dimension
  service_namespace  = aws_appautoscaling_target.ecs_target[each.key].service_namespace

  step_scaling_policy_configuration {
    adjustment_type         = each.value.scale_out.step_scaling_policy_conf.adjustment_type
    cooldown                = each.value.scale_out.step_scaling_policy_conf.cooldown
    metric_aggregation_type = each.value.scale_out.step_scaling_policy_conf.metric_aggregation_type

    dynamic "step_adjustment" {
      for_each = each.value.scale_out.step_scaling_policy_conf.step_adjustment

      content {
        metric_interval_lower_bound = step_adjustment.value.metric_interval_lower_bound
        metric_interval_upper_bound = step_adjustment.value.metric_interval_upper_bound
        scaling_adjustment          = step_adjustment.value.scaling_adjustment
      }
    }
  }
}

#---------------------------------------
# ECS 태스크 확장을 시작하는 CPU 사용률 경보
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_metric_alarm
#---------------------------------------
resource "aws_cloudwatch_metric_alarm" "ecs_cpu_scale_out_alert" {
  for_each = var.ecs_cpu_scale_out_alert

  alarm_name          = each.value.alarm_name
  comparison_operator = each.value.comparison_operator
  evaluation_periods  = each.value.evaluation_periods
  metric_name         = each.value.metric_name
  namespace           = each.value.namespace
  period              = each.value.period
  statistic           = each.value.statistic
  threshold           = each.value.threshold

  dimensions = {
    ClusterName = aws_ecs_cluster.ecs_cluster[each.value.dimensions.cluster_name].name
    ServiceName = aws_ecs_service.ecs_service[each.value.dimensions.service_name].name
  }

  # 알람 발동 시 어떤 정책을 사용할지 연결
  alarm_actions = [
    aws_appautoscaling_policy.ecs_policy_scale_out[each.key].arn
  ]

  tags = merge(var.tags, {
    Name = "${each.value.alarm_name}-${each.value.env}"
  })
}
