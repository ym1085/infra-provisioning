mock_provider "aws" {
  override_during = plan
}

variables {
  dev_aws_account_id = "000000000000"
}

run "create_subnet_pair_per_zone" {
  command = plan

  assert {
    condition = (
      length(output.private_subnet_ids) == length(local.zones) &&
      length(output.public_subnet_ids) == length(local.zones) &&
      length(distinct(local.zones)) >= 2
    )
    error_message = "개발 EKS에 사용할 두 개 이상의 가용 영역마다 서브넷 쌍이 필요합니다."
  }
}

run "reject_invalid_dev_account" {
  command = plan

  variables {
    dev_aws_account_id = "dev"
  }

  expect_failures = [var.dev_aws_account_id]
}
