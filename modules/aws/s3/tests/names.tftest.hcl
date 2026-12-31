mock_provider "aws" {
  override_during = plan
}

variables {
  project_name = "sample"
  env          = "dev"
  tags         = {}

  s3_bucket = {
    for name in ["logs", "photos"] : name => {
      bucket_name          = name
      versioning_status    = "Enabled"
      encryption_algorithm = "AES256"

      public_access_block = {
        block_public_acls       = true
        block_public_policy     = true
        ignore_public_acls      = true
        restrict_public_buckets = true
      }
    }
  }
}

run "names_follow_each_bucket" {
  command = plan

  assert {
    condition = (
      aws_s3_bucket.this["logs"].bucket == "sample-logs-dev" &&
      aws_s3_bucket.this["logs"].tags["Name"] == "sample-logs-dev" &&
      aws_s3_bucket.this["photos"].bucket == "sample-photos-dev" &&
      aws_s3_bucket.this["photos"].tags["Name"] == "sample-photos-dev"
    )
    error_message = "버킷의 실제 이름과 태그에 프로젝트와 환경이 같게 들어가야 합니다."
  }

  assert {
    condition     = keys(output.s3_bucket_arns) == ["logs", "photos"]
    error_message = "버킷마다 입력한 키로 ARN을 출력해야 합니다."
  }
}

run "reject_disabled_versioning" {
  command = plan

  variables {
    s3_bucket = {
      photos = merge(var.s3_bucket.photos, {
        versioning_status = "Disabled"
      })
    }
  }

  expect_failures = [var.s3_bucket]
}

run "reject_invalid_bucket_name" {
  command = plan

  variables {
    project_name = "sample_app"
  }

  expect_failures = [aws_s3_bucket.this]
}
