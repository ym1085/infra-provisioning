mock_provider "aws" {
  override_during = plan
}

run "names_follow_each_bucket" {
  command = plan

  variables {
    tags = {}
    s3_bucket = {
      for env in ["dev", "stg"] : env => {
        bucket_name          = "example-logs"
        env                  = env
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
    condition     = alltrue([for env, bucket in aws_s3_bucket.this : bucket.tags.Name == "example-logs-${env}"])
    error_message = "버킷 이름 태그는 버킷별 환경과 일치해야 합니다."
  }
}
