variable "project_name" {
  description = "리소스 이름과 태그에 사용할 프로젝트"
  type        = string
  nullable    = false

  validation {
    condition     = var.project_name == "farm-market"
    error_message = "개발 스택의 프로젝트는 farm-market이어야 합니다."
  }
}

variable "env" {
  description = "배포 환경"
  type        = string
  nullable    = false

  validation {
    condition     = var.env == "dev"
    error_message = "개발 스택의 환경은 dev여야 합니다."
  }
}

variable "dev_aws_account_id" {
  description = "배포 전에 확인한 개발 계정 ID. 배포 환경변수로 별도 주입한다."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[0-9]{12}$", var.dev_aws_account_id))
    error_message = "개발용 AWS 계정 ID 12자리를 지정하세요."
  }
}

# VPC와 가용 영역별 서브넷
variable "vpc_cidr" {
  description = "개발 VPC IPv4 대역"
  type        = string
  nullable    = false
}

variable "zones" {
  description = "서브넷 생성 순서에 맞춘 서울 리전 가용 영역 접미사"
  type        = list(string)
  nullable    = false

  validation {
    condition     = length(distinct(var.zones)) == length(var.zones) && length(var.zones) >= 2
    error_message = "EKS용 가용 영역은 중복 없이 두 개 이상 지정하세요."
  }
}

variable "subnets" {
  description = "public-가용영역 또는 private-가용영역 키에 대응하는 서브넷 IPv4 대역"
  type        = map(string)
  nullable    = false
}

variable "enable_single_nat_gateway" {
  description = "프라이빗 서브넷에서 NAT 게이트웨이 하나를 공유할지 여부"
  type        = bool
  nullable    = false
}
