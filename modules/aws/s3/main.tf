#---------------------------------------
# S3 버킷
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket
#---------------------------------------
resource "aws_s3_bucket" "s3" {
  for_each = var.s3_bucket

  bucket = "${each.value.bucket_name}-${each.value.env}"

  tags = merge(var.tags, {
    Name = "${each.value.bucket_name}-${local.env}"
  })

  lifecycle {
    ignore_changes = all
  }
}

#---------------------------------------
# S3 객체 버전 관리
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_versioning
#---------------------------------------
resource "aws_s3_bucket_versioning" "versioning" {
  for_each = var.s3_bucket

  bucket = aws_s3_bucket.s3[each.key].id

  versioning_configuration {
    status = each.value.bucket_versioning.versioning_configuration.status
  }

  lifecycle {
    ignore_changes = all
  }
}

#---------------------------------------
# S3 객체 기본 암호화
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_server_side_encryption_configuration
#---------------------------------------
resource "aws_s3_bucket_server_side_encryption_configuration" "server_side_encrypt" {
  for_each = var.s3_bucket

  bucket = aws_s3_bucket.s3[each.key].id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = each.value.server_side_encryption.rule.apply_server_side_encryption_by_default.sse_algorithm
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
resource "aws_s3_bucket_public_access_block" "public_access_block" {
  for_each = var.s3_bucket

  bucket                  = aws_s3_bucket.s3[each.key].id
  block_public_acls       = each.value.public_access_block.block_public_acls
  block_public_policy     = each.value.public_access_block.block_public_policy
  ignore_public_acls      = each.value.public_access_block.ignore_public_acls
  restrict_public_buckets = each.value.public_access_block.restrict_public_buckets

  lifecycle {
    ignore_changes = all
  }
}
