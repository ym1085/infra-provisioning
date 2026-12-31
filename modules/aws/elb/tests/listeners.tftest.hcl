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
  project_name       = "sample"
  env                = "dev"
  vpc_id             = "vpc-00000000000000001"
  public_subnet_ids  = ["subnet-00000000000000001", "subnet-00000000000000002"]
  security_group_ids = { web = "sg-00000000000000001" }
  tags               = {}
  alb_listener_rule  = {}

  alb = {
    web = {
      name                       = "web"
      security_group_key         = "web"
      internal                   = false
      load_balancer_type         = "application"
      enable_deletion_protection = false
      idle_timeout               = 60
    }
  }

  target_group = {
    api = {
      name        = "api"
      port        = 8080
      protocol    = "HTTP"
      target_type = "ip"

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

run "names_include_project_and_environment" {
  command = plan

  assert {
    condition = (
      aws_lb.this["web"].name == "sample-web-dev" &&
      aws_lb.this["web"].tags["Name"] == "sample-web-dev" &&
      aws_lb_target_group.this["api"].name == "sample-api-dev" &&
      aws_lb_target_group.this["api"].tags["Name"] == "sample-api-dev"
    )
    error_message = "로드 밸런서와 대상 그룹의 이름과 태그에 프로젝트와 환경이 같게 들어가야 합니다."
  }
}

run "https_uses_registered_certificate" {
  command = plan

  variables {
    certificate_arns = {
      web = "arn:aws:acm:us-east-1:000000000000:certificate/00000000-0000-0000-0000-000000000001"
    }

    alb_listener = {
      web = merge(var.alb_listener.web, {
        port            = 443
        protocol        = "HTTPS"
        certificate_key = "web"
        ssl_policy      = "ELBSecurityPolicy-TLS13-1-2-2021-06"
      })
    }
  }

  assert {
    condition = (
      aws_lb_listener.this["web"].certificate_arn == var.certificate_arns.web &&
      aws_lb_listener.this["web"].ssl_policy == "ELBSecurityPolicy-TLS13-1-2-2021-06"
    )
    error_message = "HTTPS 리스너는 지정한 인증서와 보안 정책을 사용해야 합니다."
  }
}

run "redirect_http_to_https" {
  command = plan

  variables {
    alb_listener = {
      web = merge(var.alb_listener.web, {
        default_action = {
          type = "redirect"

          redirect = {
            port        = "443"
            protocol    = "HTTPS"
            status_code = "HTTP_301"
          }
        }
      })
    }
  }

  assert {
    condition = (
      aws_lb_listener.this["web"].default_action[0].redirect[0].port == "443" &&
      aws_lb_listener.this["web"].default_action[0].redirect[0].protocol == "HTTPS" &&
      aws_lb_listener.this["web"].default_action[0].redirect[0].status_code == "HTTP_301"
    )
    error_message = "HTTP 요청을 지정한 HTTPS 주소로 옮겨야 합니다."
  }
}

run "fixed_response_without_target" {
  command = plan

  variables {
    alb_listener = {
      web = merge(var.alb_listener.web, {
        default_action = {
          type = "fixed-response"

          fixed_response = {
            content_type = "text/plain"
            status_code  = "404"
          }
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

run "reject_redirect_with_target" {
  command = plan

  variables {
    alb_listener = {
      web = merge(var.alb_listener.web, {
        default_action = {
          type             = "redirect"
          target_group_key = "api"

          redirect = {
            port        = "443"
            protocol    = "HTTPS"
            status_code = "HTTP_301"
          }
        }
      })
    }
  }

  expect_failures = [var.alb_listener]
}

run "reject_https_without_certificate" {
  command = plan

  variables {
    alb_listener = {
      web = merge(var.alb_listener.web, {
        port       = 443
        protocol   = "HTTPS"
        ssl_policy = "ELBSecurityPolicy-TLS13-1-2-2021-06"
      })
    }
  }

  expect_failures = [var.alb_listener]
}

run "reject_https_without_ssl_policy" {
  command = plan

  variables {
    certificate_arns = {
      web = "arn:aws:acm:us-east-1:000000000000:certificate/00000000-0000-0000-0000-000000000001"
    }

    alb_listener = {
      web = merge(var.alb_listener.web, {
        port            = 443
        protocol        = "HTTPS"
        certificate_key = "web"
      })
    }
  }

  expect_failures = [var.alb_listener]
}

run "reject_http_with_certificate" {
  command = plan

  variables {
    certificate_arns = {
      web = "arn:aws:acm:us-east-1:000000000000:certificate/00000000-0000-0000-0000-000000000001"
    }

    alb_listener = {
      web = merge(var.alb_listener.web, {
        certificate_key = "web"
        ssl_policy      = "ELBSecurityPolicy-TLS13-1-2-2021-06"
      })
    }
  }

  expect_failures = [var.alb_listener]
}

run "domain_points_to_load_balancer" {
  command = plan

  variables {
    route_zone_ids = { main = "Z00000000000000000001" }

    alb_domain = {
      web = {
        domain_name       = "app.example.test"
        zone_key          = "main"
        load_balancer_key = "web"
      }
    }
  }

  assert {
    condition = (
      aws_route53_record.this["web"].name == "app.example.test" &&
      aws_route53_record.this["web"].zone_id == "Z00000000000000000001" &&
      one(aws_route53_record.this["web"].alias).name == aws_lb.this["web"].dns_name
    )
    error_message = "도메인은 지정한 영역에서 로드 밸런서 주소로 연결되어야 합니다."
  }
}

run "reject_unknown_domain_zone" {
  command = plan

  variables {
    alb_domain = {
      web = {
        domain_name       = "app.example.test"
        zone_key          = "missing"
        load_balancer_key = "web"
      }
    }
  }

  expect_failures = [var.alb_domain]
}

run "reject_duplicate_rule_priority" {
  command = plan

  variables {
    alb_listener_rule = {
      for name in ["orders", "users"] : name => {
        type             = "forward"
        path             = ["/${name}/*"]
        listener_key     = "web"
        target_group_key = "api"
        priority         = 10
      }
    }
  }

  expect_failures = [var.alb_listener_rule]
}

run "reject_long_load_balancer_name" {
  command = plan

  variables {
    alb = {
      web = merge(var.alb.web, { name = "name-that-is-too-long-to-use" })
    }
  }

  expect_failures = [aws_lb.this]
}
