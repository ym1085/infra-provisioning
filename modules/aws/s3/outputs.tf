output "s3_bucket_names" {
  description = "생성된 S3 버킷명 목록"
  value = {
    for key, bucket in aws_s3_bucket.this : key => bucket.bucket
  }
}

output "s3_bucket_arns" {
  description = "버킷 키별 ARN. IAM 정책의 대상으로 사용한다."
  value = {
    for key, bucket in aws_s3_bucket.this : key => bucket.arn
  }
}
