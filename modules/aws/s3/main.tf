#---------------------------------------
# S3 버킷
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket
#---------------------------------------
resource "aws_s3_bucket" "this" {
  for_each = var.s3_bucket

  bucket = local.bucket_names[each.key]

  tags = merge(var.tags, {
    Name = local.bucket_names[each.key]
  })

  # 저장된 파일을 잃지 않도록 버킷 삭제를 막는다.
  lifecycle {
    prevent_destroy = true

    precondition {
      condition     = can(regex("^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$", local.bucket_names[each.key]))
      error_message = "프로젝트와 환경을 붙인 버킷 이름은 소문자, 숫자, 점, 하이픈으로 3자 이상 63자 이하여야 합니다."
    }
  }
}

#---------------------------------------
# S3 객체 버전 관리
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_versioning
#---------------------------------------
resource "aws_s3_bucket_versioning" "this" {
  for_each = var.s3_bucket

  bucket = aws_s3_bucket.this[each.key].id

  versioning_configuration {
    status = each.value.versioning_status
  }
}

#---------------------------------------
# S3 객체 기본 암호화
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_server_side_encryption_configuration
#---------------------------------------
resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  for_each = var.s3_bucket

  bucket = aws_s3_bucket.this[each.key].id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = each.value.encryption_algorithm
    }
  }
}

#---------------------------------------
# S3 버킷 공개 접근 차단
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_public_access_block
#---------------------------------------
resource "aws_s3_bucket_public_access_block" "this" {
  for_each = var.s3_bucket

  bucket                  = aws_s3_bucket.this[each.key].id
  block_public_acls       = each.value.public_access_block.block_public_acls
  block_public_policy     = each.value.public_access_block.block_public_policy
  ignore_public_acls      = each.value.public_access_block.ignore_public_acls
  restrict_public_buckets = each.value.public_access_block.restrict_public_buckets
}
