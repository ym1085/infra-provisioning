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

  lifecycle {
    ignore_changes = all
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

  lifecycle {
    ignore_changes = all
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

  lifecycle {
    ignore_changes = all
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

  lifecycle {
    ignore_changes = all
  }
}
