variable "availability_zones" {
  description = "서브넷 ID 목록과 같은 순서의 가용 영역 이름"
  type        = list(string)
  nullable    = false

  validation {
    condition     = length(var.availability_zones) == length(distinct(var.availability_zones))
    error_message = "가용 영역 이름은 중복될 수 없습니다."
  }
}

# 네트워크 설정
variable "public_subnet_ids" {
  description = "가용 영역 순서에 맞춘 퍼블릭 서브넷 ID"
  type        = list(string)

  validation {
    condition     = length(var.public_subnet_ids) == 0 || length(var.public_subnet_ids) == length(var.availability_zones)
    error_message = "퍼블릭 서브넷은 비워 두거나 가용 영역마다 하나씩 지정하세요."
  }
}

variable "private_subnet_ids" {
  description = "가용 영역 순서에 맞춘 프라이빗 서브넷 ID"
  type        = list(string)

  validation {
    condition     = length(var.private_subnet_ids) == 0 || length(var.private_subnet_ids) == length(var.availability_zones)
    error_message = "프라이빗 서브넷은 비워 두거나 가용 영역마다 하나씩 지정하세요."
  }
}

# IAM 설정
variable "iam_instance_profile" {
  description = "EC2에 연결할 IAM 인스턴스 프로파일"
  type = map(object({
    name      = optional(string)
    role_name = optional(string)
  }))
}

# EC2 설정
variable "ec2_instance" {
  description = "EC2 생성 정보 입력"
  type = map(object({
    enabled       = bool
    ami_type      = string
    instance_type = string

    subnet_type                 = string
    availability_zone           = string
    associate_public_ip_address = bool
    disable_api_termination     = bool
    instance_name               = string
    security_group_key          = string
    env                         = string

    script_file_name     = optional(string)
    iam_instance_profile = optional(string)
    key_pair_name        = optional(string)
    private_ip           = optional(string)

    root_block_device = object({
      volume_type           = optional(string)
      volume_size           = optional(number)
      delete_on_termination = optional(bool)
      encrypted             = optional(bool)
    })

    owners = string

    filter = list(object({
      name   = optional(string)
      values = optional(list(string))
    }))
  }))

  validation {
    condition = alltrue([
      for instance in values(var.ec2_instance) :
      try(contains(keys(local.subnet_ids_by_type[instance.subnet_type]), instance.availability_zone), false)
      if instance.enabled
    ])
    error_message = "생성할 인스턴스의 서브넷 유형과 가용 영역에 맞는 서브넷 ID를 지정하세요."
  }
}

variable "ec2_key_pair" {
  description = "EC2 접속에 사용할 키 페어"
  type = map(object({
    name = string
    env  = string
  }))
  default = {}
}

# 공통 태그 설정
variable "tags" {
  description = "공통 태그 설정"
  type        = map(string)
}

variable "security_group_ids" {
  description = "보안 그룹 모듈에서 전달한 그룹 키별 ID"
  type        = map(string)
  nullable    = false
}
