#---------------------------------------
# 애플리케이션 로드 밸런서
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb
#---------------------------------------
resource "aws_lb" "this" {
  for_each = var.alb

  name               = local.alb_names[each.key]
  internal           = each.value.internal
  load_balancer_type = each.value.load_balancer_type
  subnets            = var.public_subnet_ids
  security_groups    = [var.security_group_ids[each.value.security_group_key]]

  enable_deletion_protection = each.value.enable_deletion_protection
  idle_timeout               = each.value.idle_timeout

  tags = merge(var.tags, {
    Name = local.alb_names[each.key]
  })

  # name, internal, load_balancer_type은 바로 바꾸지 않는다. 대상 그룹은 로드 밸런서 하나에만 연결된다.
  # 로드 밸런서, 리스너, 대상 그룹, ECS 서비스의 새 키를 추가하고 도메인을 옮긴 뒤 옛 키를 지운다.
  lifecycle {
    create_before_destroy = true

    precondition {
      condition     = length(local.alb_names[each.key]) <= 32
      error_message = "프로젝트와 환경을 붙인 로드 밸런서 이름은 32자 이내여야 합니다."
    }
  }
}

#---------------------------------------
# 도메인을 로드 밸런서 주소에 연결하는 DNS 레코드
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_record
#---------------------------------------
resource "aws_route53_record" "this" {
  for_each = var.alb_domain

  zone_id = var.route_zone_ids[each.value.zone_key]
  name    = each.value.domain_name
  type    = "A"

  alias {
    name                   = aws_lb.this[each.value.load_balancer_key].dns_name
    zone_id                = aws_lb.this[each.value.load_balancer_key].zone_id
    evaluate_target_health = true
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

  certificate_arn = each.value.certificate_key == null ? null : var.certificate_arns[each.value.certificate_key]
  ssl_policy      = each.value.ssl_policy

  default_action {
    type = each.value.default_action.type
    target_group_arn = each.value.default_action.type == "forward" ? (
      aws_lb_target_group.this[each.value.default_action.target_group_key].arn
    ) : null

    dynamic "fixed_response" {
      for_each = each.value.default_action.fixed_response[*]

      content {
        content_type = fixed_response.value.content_type
        message_body = fixed_response.value.message_body
        status_code  = fixed_response.value.status_code
      }
    }

    dynamic "redirect" {
      for_each = each.value.default_action.redirect[*]

      content {
        port        = redirect.value.port
        protocol    = redirect.value.protocol
        status_code = redirect.value.status_code
      }
    }
  }

  tags = merge(var.tags, {
    Name = local.listener_names[each.key]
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
  name        = local.target_group_names[each.key]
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
    Name = local.target_group_names[each.key]
  })

  # port, protocol, target_type, vpc_id를 바꾸면 같은 이름으로 새로 만들다 실패한다.
  # 새 키를 추가하고 리스너를 옮긴 뒤 옛 키를 지운다.
  lifecycle {
    create_before_destroy = true

    precondition {
      condition     = length(local.target_group_names[each.key]) <= 32
      error_message = "프로젝트와 환경을 붙인 대상 그룹 이름은 32자 이내여야 합니다."
    }
  }
}
