mock_provider "aws" {
  override_during = plan

  override_resource {
    target = aws_security_group.this["web"]
    values = { id = "sg-00000000000000001" }
  }

  override_resource {
    target = aws_security_group.this["app"]
    values = { id = "sg-00000000000000003" }
  }
}

variables {
  vpc_id = "vpc-00000000000000001"

  security_groups = {
    app = { name = "api", description = "API" }
    web = { name = "frontend", description = "Frontend" }
  }

  rules = {
    https = {
      security_group_key = "web"
      direction          = "ingress"
      description        = "HTTPS"
      ip_protocol        = "tcp"
      from_port          = 443
      to_port            = 443
      cidr_ipv4          = "10.1.0.0/16"
    }
    backend = {
      security_group_key = "web"
      direction          = "egress"
      description        = "API"
      ip_protocol        = "tcp"
      from_port          = 8080
      to_port            = 8080
      peer_group_key     = "app"
    }
  }
}

run "connect_groups_by_key" {
  command = plan

  assert {
    condition = (
      length(output.security_group_ids) == 2 &&
      aws_vpc_security_group_egress_rule.this["backend"].security_group_id == output.security_group_ids.web &&
      aws_vpc_security_group_ingress_rule.this["https"].cidr_ipv4 == "10.1.0.0/16" &&
      aws_vpc_security_group_egress_rule.this["backend"].referenced_security_group_id == output.security_group_ids.app
    )
    error_message = "CIDR과 그룹 참조를 방향별 규칙에 연결해야 합니다."
  }
}

run "external_group" {
  command = plan

  variables {
    rules = {
      external = merge(var.rules.backend, {
        peer_group_key         = null
        peer_security_group_id = "sg-00000000000000002"
      })
    }
  }

  assert {
    condition     = aws_vpc_security_group_egress_rule.this["external"].referenced_security_group_id == "sg-00000000000000002"
    error_message = "외부 그룹 ID를 그대로 사용해야 합니다."
  }
}

run "reject_mixed" {
  command = plan

  variables {
    rules = { invalid = merge(var.rules.https, { peer_group_key = "app" }) }
  }

  expect_failures = [var.rules]
}

run "reject_unknown" {
  command = plan

  variables {
    rules = { invalid = merge(var.rules.https, { security_group_key = "missing" }) }
  }

  expect_failures = [var.rules]
}

run "reject_empty" {
  command = plan

  variables {
    rules = { invalid = merge(var.rules.https, { cidr_ipv4 = null }) }
  }

  expect_failures = [var.rules]
}

run "reject_invalid_direction" {
  command = plan

  variables {
    rules = { invalid = merge(var.rules.https, { direction = "both" }) }
  }

  expect_failures = [var.rules]
}

run "reject_ipv6" {
  command = plan

  variables {
    rules = { invalid = merge(var.rules.https, { cidr_ipv4 = "2001:db8::/64" }) }
  }

  expect_failures = [var.rules]
}

run "reject_reversed_ports" {
  command = plan

  variables {
    rules = { invalid = merge(var.rules.https, { from_port = 444 }) }
  }

  expect_failures = [var.rules]
}
