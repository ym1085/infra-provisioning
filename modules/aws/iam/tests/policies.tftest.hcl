mock_provider "aws" {
  override_during = plan
}

variables {
  project_name          = "sample"
  env                   = "dev"
  iam_policy_attachment = {}
  iam_instance_profile  = {}
  tags                  = {}
  iam_custom_policy     = {}

  iam_custom_role = {
    execution = {
      name        = "ecs-execution"
      description = "ECS execution role"

      statement = {
        Sid       = "AllowEcsTasks"
        Action    = "sts:AssumeRole"
        Effect    = "Allow"
        Principal = { Service = "ecs-tasks.amazonaws.com" }
      }
    }
  }

  iam_managed_policy = {
    read = { arn = "arn:aws:iam::aws:policy/ReadOnlyAccess" }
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

run "conditions_stay_in_policies" {
  command = plan

  variables {
    iam_custom_role = {
      execution = merge(var.iam_custom_role.execution, {
        statement = merge(var.iam_custom_role.execution.statement, {
          Condition = { StringEquals = { "aws:SourceAccount" = ["000000000000"] } }
        })
      })
    }

    iam_custom_policy = {
      photos = {
        name = "photos"

        statements = [
          {
            Sid       = "ReadPhotos"
            Action    = ["s3:GetObject"]
            Effect    = "Allow"
            Resource  = ["arn:aws:s3:::sample-photos-dev/*"]
            Condition = { Bool = { "aws:SecureTransport" = ["true"] } }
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
      jsondecode(aws_iam_role.this["execution"].assume_role_policy).Statement.Condition ==
      { StringEquals = { "aws:SourceAccount" = ["000000000000"] } }
    )
    error_message = "역할에 적은 조건이 신뢰 정책에 들어가야 합니다."
  }

  assert {
    condition = (
      jsondecode(aws_iam_policy.this["photos"].policy).Statement[0].Condition ==
      { Bool = { "aws:SecureTransport" = ["true"] } }
    )
    error_message = "권한에 적은 조건이 정책에 들어가야 합니다."
  }

  assert {
    condition     = !can(jsondecode(aws_iam_policy.this["photos"].policy).Statement[1].Condition)
    error_message = "조건을 적지 않은 권한에는 조건 항목이 없어야 합니다."
  }
}

run "attachment_uses_role_and_policy_keys" {
  command = plan

  variables {
    iam_policy_attachment = {
      first = {
        role_key   = "execution"
        policy_key = "read"
      }
    }
  }

  assert {
    condition = (
      keys(aws_iam_role_policy_attachment.this) == ["execution/read"] &&
      aws_iam_role_policy_attachment.this["execution/read"].policy_arn == var.iam_managed_policy.read.arn
    )
    error_message = "정책 연결은 입력 키가 아닌 역할과 정책의 키로 구분해야 합니다."
  }
}

run "reject_duplicate_attachment" {
  command = plan

  variables {
    iam_policy_attachment = {
      first = {
        role_key   = "execution"
        policy_key = "read"
      }

      second = {
        role_key   = "execution"
        policy_key = "read"
      }
    }
  }

  expect_failures = [var.iam_policy_attachment]
}

run "reject_korean_role_description" {
  command = plan

  variables {
    iam_custom_role = {
      execution = merge(var.iam_custom_role.execution, {
        description = "ECS 실행 역할"
      })
    }
  }

  expect_failures = [var.iam_custom_role]
}

run "role_reads_only_selected_secret" {
  command = plan

  variables {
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

run "instance_profile_uses_input_key" {
  command = plan

  variables {
    iam_custom_role = {
      web = {
        name = "web-server"

        statement = {
          Sid       = "AllowEc2"
          Action    = "sts:AssumeRole"
          Effect    = "Allow"
          Principal = { Service = "ec2.amazonaws.com" }
        }
      }
    }

    iam_instance_profile = {
      web = {
        name     = "web-server"
        role_key = "web"
      }
    }
  }

  assert {
    condition     = output.iam_instance_profile["web"].name == "sample-web-server-dev"
    error_message = "인스턴스 프로파일은 입력한 키로 조회할 수 있어야 합니다."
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
