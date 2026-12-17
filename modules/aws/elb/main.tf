#---------------------------------------
# 애플리케이션 로드 밸런서
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb
#---------------------------------------
resource "aws_lb" "this" {
  for_each = var.alb

  name               = "${each.value.name}-${each.value.env}"
  internal           = each.value.internal
  load_balancer_type = each.value.load_balancer_type
  subnets            = var.public_subnet_ids
  security_groups    = [var.security_group_ids[each.value.security_group_key]]

  enable_deletion_protection       = each.value.enable_deletion_protection
  enable_cross_zone_load_balancing = each.value.enable_cross_zone_load_balancing
  idle_timeout                     = each.value.idle_timeout

  tags = merge(var.tags, {
    Name = "${each.value.name}-${each.value.env}"
  })

  lifecycle {
    create_before_destroy = true
  }
}

#---------------------------------------
# ALB 요청을 수신하는 리스너
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_listener
#---------------------------------------
resource "aws_lb_listener" "this" {
  for_each = var.alb_listener

  load_balancer_arn = aws_lb.this[each.value.load_balancer_key].arn
  port              = each.value.port
  protocol          = each.value.protocol

  dynamic "default_action" {
    for_each = each.value.default_action.type == "forward" ? [1] : []

    content {
      type             = each.value.default_action.type
      target_group_arn = aws_lb_target_group.this[each.value.default_action.target_group_key].arn
    }
  }

  dynamic "default_action" {
    for_each = each.value.default_action.type == "fixed-response" ? [1] : []

    content {
      type = each.value.default_action.type
      fixed_response {
        content_type = each.value.default_action.fixed_response.content_type
        message_body = each.value.default_action.fixed_response.message_body
        status_code  = each.value.default_action.fixed_response.status_code
      }
    }
  }

  tags = merge(var.tags, {
    Name = "${each.value.name}-${each.value.env}"
  })

  lifecycle {
    create_before_destroy = true
  }
}

#---------------------------------------
# ALB 요청 라우팅 규칙
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_listener_rule
#---------------------------------------
resource "aws_lb_listener_rule" "this" {
  for_each = var.alb_listener_rule

  listener_arn = aws_lb_listener.this[each.value.listener_key].arn
  priority     = each.value.priority

  condition {
    path_pattern {
      values = each.value.path
    }
  }

  action {
    type             = each.value.type
    target_group_arn = aws_lb_target_group.this[each.value.target_group_key].arn
  }

  lifecycle {
    create_before_destroy = true
  }
}

#---------------------------------------
# ALB 요청을 전달할 대상 그룹
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_target_group
#---------------------------------------
resource "aws_lb_target_group" "this" {
  for_each = var.target_group

  vpc_id      = var.vpc_id
  name        = "${each.value.name}-${each.value.env}"
  port        = each.value.port
  protocol    = each.value.protocol
  target_type = each.value.target_type

  health_check {
    path                = each.value.health_check.path
    enabled             = each.value.health_check.enabled
    healthy_threshold   = each.value.health_check.healthy_threshold
    interval            = each.value.health_check.interval
    port                = each.value.health_check.port
    protocol            = each.value.health_check.protocol
    timeout             = each.value.health_check.timeout
    unhealthy_threshold = each.value.health_check.unhealthy_threshold
  }

  tags = merge(var.tags, {
    Name = "${each.value.name}-${each.value.env}"
  })

  lifecycle {
    create_before_destroy = true
  }
}
