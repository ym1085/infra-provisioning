variable "s3_bucket" {
  description = "버킷 키별 이름, 환경, 버전 관리와 암호화 설정"
  type = map(object({
    bucket_name          = string
    env                  = string
    versioning_status    = string
    encryption_algorithm = string

    public_access_block = object({
      block_public_acls       = bool
      block_public_policy     = bool
      ignore_public_acls      = bool
      restrict_public_buckets = bool
    })
  }))
}

# 공통 태그 설정
variable "tags" {
  description = "공통 태그 설정"
  type        = map(string)
}
