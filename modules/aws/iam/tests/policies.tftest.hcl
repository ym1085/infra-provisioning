mock_provider "aws" {
  override_during = plan
}

variables {
  project_name          = "sample"
  env                   = "dev"
  iam_custom_role       = {}
  iam_policy_attachment = {}
  iam_instance_profile  = {}
  tags                  = {}
  iam_custom_policy     = {}

  iam_managed_policy = {
    read = {
      name = "ReadOnlyAccess"
      arn  = "arn:aws:iam::aws:policy/ReadOnlyAccess"
    }
  }
}

run "managed_policy_output" {
  command = plan

  assert {
    condition     = output.iam_policy_arns.read == var.iam_managed_policy.read.arn
    error_message = "관리형 정책 키로 조회한 ARN이 일치해야 합니다."
  }
}

run "policy_keeps_every_statement" {
  command = plan

  variables {
    iam_custom_policy = {
      photos = {
        name = "photos"

        statements = [
          {
            Sid      = "ReadPhotos"
            Action   = ["s3:GetObject"]
            Effect   = "Allow"
            Resource = ["arn:aws:s3:::sample-photos-dev/*"]
          },
          {
            Sid      = "ListPhotos"
            Action   = ["s3:ListBucket"]
            Effect   = "Allow"
            Resource = ["arn:aws:s3:::sample-photos-dev"]
          }
        ]
      }
    }
  }

  assert {
    condition = (
      aws_iam_policy.this["photos"].name == "sample-photos-dev" &&
      aws_iam_policy.this["photos"].tags["Name"] == "sample-photos-dev"
    )
    error_message = "정책의 실제 이름과 태그가 같아야 합니다."
  }

  assert {
    condition = (
      jsondecode(aws_iam_policy.this["photos"].policy).Version == "2012-10-17" &&
      jsondecode(aws_iam_policy.this["photos"].policy).Statement[*].Sid == ["ReadPhotos", "ListPhotos"]
    )
    error_message = "정책에 입력한 권한이 모두 들어가야 합니다."
  }
}

run "role_reads_only_selected_secret" {
  command = plan

  variables {
    iam_custom_role = {
      execution = {
        name = "ecs-execution"

        statement = {
          Sid       = "AllowEcsTasks"
          Action    = "sts:AssumeRole"
          Effect    = "Allow"
          Principal = { Service = "ecs-tasks.amazonaws.com" }
        }
      }
    }

    secret_arns = {
      database = "arn:aws:secretsmanager:us-east-1:000000000000:secret:database-AbCdEf"
      payment  = "arn:aws:secretsmanager:us-east-1:000000000000:secret:payment-AbCdEf"
    }

    secret_access = { execution = ["database"] }
  }

  assert {
    condition = (
      jsondecode(aws_iam_role_policy.this["execution"].policy).Statement[0].Action ==
      ["secretsmanager:GetSecretValue"] &&
      jsondecode(aws_iam_role_policy.this["execution"].policy).Statement[0].Resource ==
      ["arn:aws:secretsmanager:us-east-1:000000000000:secret:database-AbCdEf"]
    )
    error_message = "역할은 지정한 비밀값만 읽을 수 있어야 합니다."
  }
}

run "reject_unknown_secret_role" {
  command = plan

  variables {
    secret_arns   = { database = "arn:aws:secretsmanager:us-east-1:000000000000:secret:database-AbCdEf" }
    secret_access = { missing = ["database"] }
  }

  expect_failures = [var.secret_access]
}

run "reject_duplicate_policy_keys" {
  command = plan

  variables {
    iam_custom_policy = {
      read = {
        name = "custom-read"

        statements = [{
          Sid      = "ReadPhotos"
          Action   = ["s3:GetObject"]
          Effect   = "Allow"
          Resource = ["arn:aws:s3:::sample-photos-dev/*"]
        }]
      }
    }
  }

  expect_failures = [var.iam_managed_policy]
}
