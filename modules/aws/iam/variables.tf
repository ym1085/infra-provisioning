# 프로젝트
variable "project_name" {
  description = "자원 이름에 사용할 프로젝트명"
  type        = string
}

variable "env" {
  description = "자원 이름에 사용할 환경명"
  type        = string
}

# IAM 설정
# 사용자가 생성하는 역할
variable "iam_custom_role" {
  description = "IAM Role 생성"
  type = map(object({
    name        = string
    description = optional(string)
    version     = optional(string, "2012-10-17")

    statement = object({
      Sid    = string
      Action = string
      Effect = string

      Principal = object({
        Service = string
      })

      Condition = optional(map(map(list(string))))
    })
  }))

  validation {
    condition = alltrue([
      for role in var.iam_custom_role :
      role.description == null ? true : can(regex("^[ -~]*$", role.description))
    ])
    error_message = "역할 설명은 영어로 입력하세요. AWS가 한글을 받지 않습니다."
  }
}

# 사용자가 생성하는 정책
variable "iam_custom_policy" {
  description = "IAM 사용자 생성 정책. statements에 권한을 여러 개 넣을 수 있다."
  type = map(object({
    name        = string
    description = optional(string)
    version     = optional(string, "2012-10-17")

    statements = list(object({
      Sid       = string
      Action    = list(string)
      Effect    = string
      Resource  = list(string)
      Condition = optional(map(map(list(string))))
    }))
  }))
}

# 관리형 정책
variable "iam_managed_policy" {
  description = "IAM 관리형 정책"
  type = map(object({
    arn = string
  }))

  validation {
    condition     = length(setintersection(keys(var.iam_custom_policy), keys(var.iam_managed_policy))) == 0
    error_message = "관리형 정책과 직접 정의한 정책에 서로 다른 키를 사용하세요."
  }
}

# 사용자가 생성한 역할에 정책 연결
variable "iam_policy_attachment" {
  description = "IAM Policy를 Role에 연결"
  type = map(object({
    role_key   = string
    policy_key = string
  }))

  validation {
    condition = (
      length(distinct([for item in var.iam_policy_attachment : "${item.role_key}/${item.policy_key}"])) ==
      length(var.iam_policy_attachment)
    )
    error_message = "같은 역할과 정책을 두 번 연결하지 마세요."
  }
}

# 역할이 읽을 수 있는 비밀값
variable "secret_access" {
  description = "역할 키별로 읽기를 허용할 Secret 키"
  type        = map(set(string))
  default     = {}
  nullable    = false

  validation {
    condition = alltrue([
      for role_key, secret_keys in var.secret_access :
      contains(keys(var.iam_custom_role), role_key) &&
      length(secret_keys) > 0 &&
      length(setsubtract(secret_keys, keys(var.secret_arns))) == 0
    ])
    error_message = "등록된 역할 키와 하나 이상의 등록된 Secret 키를 지정하세요."
  }
}

variable "secret_arns" {
  description = "Secret 키별 ARN. JSON 키를 붙이지 않은 원본 ARN을 전달한다."
  type        = map(string)
  default     = {}
  nullable    = false
}

# EC2 인스턴스 프로파일
variable "iam_instance_profile" {
  description = "EC2에 연결할 IAM 인스턴스 프로파일"
  type = map(object({
    name     = string
    role_key = string
  }))
}

# 공통 태그 설정
variable "tags" {
  description = "공통 태그 설정"
  type        = map(string)
}
