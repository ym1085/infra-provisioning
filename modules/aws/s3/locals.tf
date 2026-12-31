locals {
  bucket_names = {
    for key, bucket in var.s3_bucket : key => "${var.project_name}-${bucket.bucket_name}-${var.env}"
  }
}
