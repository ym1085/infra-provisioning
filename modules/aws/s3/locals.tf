locals {
  bucket_names = {
    for key, bucket in var.s3_bucket : key => "${bucket.bucket_name}-${bucket.env}"
  }
}
