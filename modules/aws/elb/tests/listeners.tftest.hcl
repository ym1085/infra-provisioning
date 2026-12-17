mock_provider "aws" {
  override_during = plan

  mock_resource "aws_lb" {
    defaults = { arn = "arn:aws:elasticloadbalancing:us-east-1:000000000000:loadbalancer/app/web/0000000000000001" }
  }

  mock_resource "aws_lb_target_group" {
    defaults = { arn = "arn:aws:elasticloadbalancing:us-east-1:000000000000:targetgroup/api/0000000000000001" }
  }
}

variables {
  vpc_id             = "vpc-00000000000000001"
  public_subnet_ids  = ["subnet-00000000000000001", "subnet-00000000000000002"]
  security_group_ids = { web = "sg-00000000000000001" }
  tags               = {}
  alb_listener_rule  = {}

  alb = {
    web = {
      name                             = "web"
      env                              = "dev"
      security_group_key               = "web"
      internal                         = false
      load_balancer_type               = "application"
      enable_deletion_protection       = false
      enable_cross_zone_load_balancing = true
      idle_timeout                     = 60
    }
  }

  target_group = {
    api = {
      name        = "api"
      port        = 8080
      protocol    = "HTTP"
      target_type = "ip"
      env         = "dev"

      health_check = {
        path                = "/"
        enabled             = true
        healthy_threshold   = 2
        interval            = 30
        port                = 8080
        protocol            = "HTTP"
        timeout             = 5
        unhealthy_threshold = 3
      }
    }
  }

  alb_listener = {
    web = {
      name              = "web"
      env               = "dev"
      port              = 80
      protocol          = "HTTP"
      load_balancer_key = "web"
      default_action    = { type = "forward", target_group_key = "api" }
    }
  }
}

run "forward_to_api" {
  command = plan

  assert {
    condition     = aws_lb_listener.this["web"].default_action[0].target_group_arn == output.alb_target_group_arn.api
    error_message = "전달 대상은 설정한 대상 그룹의 ARN이어야 합니다."
  }
}

run "fixed_response_without_target" {
  command = plan

  variables {
    alb_listener = {
      web = merge(var.alb_listener.web, {
        default_action = {
          type           = "fixed-response"
          fixed_response = { content_type = "text/plain", status_code = "404" }
        }
      })
    }
  }

  assert {
    condition     = aws_lb_listener.this["web"].default_action[0].fixed_response[0].status_code == "404"
    error_message = "대상 그룹 없이 고정 응답을 설정할 수 있어야 합니다."
  }
}

run "reject_unknown_target" {
  command = plan

  variables {
    alb_listener = {
      web = merge(var.alb_listener.web, { default_action = { type = "forward", target_group_key = "missing" } })
    }
  }

  expect_failures = [var.alb_listener]
}
