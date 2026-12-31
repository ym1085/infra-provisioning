# 프로젝트
variable "project_name" {
  description = "자원 이름에 사용할 프로젝트명"
  type        = string
}

variable "env" {
  description = "자원 이름에 사용할 환경명"
  type        = string
}

# 버킷 설정
variable "s3_bucket" {
  description = "버킷 키별 이름, 버전 관리와 암호화 설정"
  type = map(object({
    bucket_name          = string
    versioning_status    = string
    encryption_algorithm = string

    public_access_block = object({
      block_public_acls       = bool
      block_public_policy     = bool
      ignore_public_acls      = bool
      restrict_public_buckets = bool
    })
  }))

  validation {
    condition = alltrue([
      for bucket in var.s3_bucket : contains(["Enabled", "Suspended"], bucket.versioning_status)
    ])
    error_message = "버전 관리는 Enabled 또는 Suspended로 지정하세요. 켰던 버전 관리는 Disabled로 바꿀 수 없습니다."
  }
}

# 공통 태그 설정
variable "tags" {
  description = "공통 태그 설정"
  type        = map(string)
}
