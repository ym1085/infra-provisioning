mock_provider "aws" {
  override_during = plan
}

variables {
  iam_custom_role       = {}
  iam_policy_attachment = {}
  iam_instance_profile  = {}
  tags                  = {}
  iam_custom_policy     = {}

  iam_managed_policy = {
    read = { name = "ReadOnlyAccess", arn = "arn:aws:iam::aws:policy/ReadOnlyAccess", env = "dev" }
  }
}

run "managed_policy_output" {
  command = plan

  assert {
    condition     = output.iam_policy_arns.read == var.iam_managed_policy.read.arn
    error_message = "관리형 정책 키로 조회한 ARN이 일치해야 합니다."
  }
}

run "reject_duplicate_policy_keys" {
  command = plan

  variables {
    iam_custom_policy = {
      read = { name = "custom-read", env = "dev" }
    }
  }

  expect_failures = [var.iam_managed_policy]
}
