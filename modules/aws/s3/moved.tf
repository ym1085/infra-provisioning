# 기존 배포 주소를 보존한다. Terraform 이전 주소에는 변수를 사용할 수 없다.
moved {
  from = aws_s3_bucket.s3
  to   = aws_s3_bucket.this
}

moved {
  from = aws_s3_bucket_versioning.versioning
  to   = aws_s3_bucket_versioning.this
}

moved {
  from = aws_s3_bucket_server_side_encryption_configuration.server_side_encrypt
  to   = aws_s3_bucket_server_side_encryption_configuration.this
}

moved {
  from = aws_s3_bucket_public_access_block.public_access_block
  to   = aws_s3_bucket_public_access_block.this
}
