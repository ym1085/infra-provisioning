mock_provider "aws" {
  override_during = plan
}

run "names_follow_each_bucket" {
  command = plan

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
