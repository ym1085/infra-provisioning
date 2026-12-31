mock_provider "aws" {
  override_during = plan

  mock_resource "aws_acm_certificate" {
    defaults = {
      arn = "arn:aws:acm:us-east-1:000000000000:certificate/00000000-0000-0000-0000-000000000001"

      domain_validation_options = [{
        domain_name           = "example.test"
        resource_record_name  = "_check.example.test."
        resource_record_type  = "CNAME"
        resource_record_value = "_value.acm-validations.aws."
      }]
    }
  }
}

variables {
  project_name          = "sample"
  env                   = "dev"
  tags                  = {}
  route_zone_ids        = { web = "Z00000000000000000001" }
  validation_record_ttl = 120

  acm_certificate = {
    web = {
      mode         = "create"
      domain_name  = "example.test"
      dns_validate = true
    }
  }
}

run "dns_certificate_uses_validation_record" {
  command = plan

  assert {
    condition = (
      keys(aws_route53_record.this) == ["web-example.test"] &&
      aws_route53_record.this["web-example.test"].name == "_check.example.test." &&
      length(aws_acm_certificate_validation.this["web"].validation_record_fqdns) == 1
    )
    error_message = "DNS로 확인하는 인증서는 확인용 레코드를 만들고 발급 대기에 연결해야 합니다."
  }

  assert {
    condition     = aws_acm_certificate.create_certificate["web"].tags["Name"] == "sample-web-dev"
    error_message = "인증서 이름 태그에 프로젝트와 환경이 들어가야 합니다."
  }
}

run "email_certificate_skips_dns_record" {
  command = plan

  variables {
    acm_certificate = {
      web = {
        mode         = "create"
        domain_name  = "example.test"
        dns_validate = false
      }
    }
  }

  assert {
    condition = (
      length(aws_route53_record.this) == 0 &&
      aws_acm_certificate.create_certificate["web"].validation_method == "EMAIL"
    )
    error_message = "이메일로 확인하는 인증서는 DNS 레코드를 만들지 않아야 합니다."
  }
}

run "reject_invalid_mode" {
  command = plan

  variables {
    acm_certificate = {
      invalid = {
        mode         = "cretae"
        domain_name  = "example.test"
        dns_validate = true
      }
    }
  }

  expect_failures = [var.acm_certificate]
}
