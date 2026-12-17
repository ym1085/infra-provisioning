mock_provider "aws" {
  override_during = plan
}

run "reject_invalid_mode" {
  command = plan

  variables {
    tags                  = {}
    route_zone_ids        = {}
    validation_record_ttl = 120
    acm_certificate = {
      invalid = { mode = "cretae", domain_name = "example.test", dns_validate = true, env = "dev" }
    }
  }

  expect_failures = [var.acm_certificate]
}
