mock_provider "aws" {
  override_during = plan

  mock_resource "aws_acm_certificate" {
    defaults = {
      arn = "arn:aws:acm:us-east-1:000000000000:certificate/00000000-0000-0000-0000-000000000001"

      domain_validation_options = [
        {
          domain_name           = "example.test"
          resource_record_name  = "_check.example.test."
          resource_record_type  = "CNAME"
          resource_record_value = "_value.acm-validations.aws."
        },
        {
          domain_name           = "*.example.test"
          resource_record_name  = "_check.example.test."
          resource_record_type  = "CNAME"
          resource_record_value = "_value.acm-validations.aws."
        }
      ]
    }
  }
}

variables {
  project_name          = "sample"
  env                   = "dev"
  tags                  = {}
  route_zone_ids        = { main = "Z00000000000000000001" }
  validation_record_ttl = 120

  acm_certificate = {
    web = {
      mode                      = "create"
      domain_name               = "example.test"
      subject_alternative_names = ["*.example.test"]
      dns_validate              = true
      zone_key                  = "main"
    }
  }
}

run "wildcard_shares_one_validation_record" {
  command = plan

  assert {
    condition = (
      keys(aws_route53_record.this) == ["example.test"] &&
      aws_route53_record.this["example.test"].name == "_check.example.test." &&
      aws_route53_record.this["example.test"].zone_id == "Z00000000000000000001"
    )
    error_message = "기본 도메인과 와일드카드는 지정한 영역에 확인용 레코드를 하나만 만들어야 합니다."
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

run "reject_dns_certificate_without_zone" {
  command = plan

  variables {
    acm_certificate = {
      web = {
        mode         = "create"
        domain_name  = "example.test"
        dns_validate = true
      }
    }
  }

  expect_failures = [var.acm_certificate]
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
