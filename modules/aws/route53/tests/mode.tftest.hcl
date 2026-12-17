mock_provider "aws" {
  override_during = plan
}

run "reject_invalid_mode" {
  command = plan

  variables {
    tags = {}
    route53_zone_settings = {
      invalid = { mode = "cretae", name = "example.test" }
    }
  }

  expect_failures = [var.route53_zone_settings]
}
