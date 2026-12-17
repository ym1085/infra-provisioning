# 프로젝트
variable "project_name" {
  description = "자원 이름에 사용할 프로젝트명"
  type        = string
}

variable "env" {
  description = "자원 이름에 사용할 환경명"
  type        = string
}

# VPC와 DNS
variable "vpc_cidr" {
  description = "VPC의 IPv4 CIDR"
  type        = string
}

variable "enable_dns_support" {
  description = "VPC의 Amazon DNS 조회 활성화 여부"
  type        = bool
}

variable "enable_dns_hostnames" {
  description = "VPC의 DNS 호스트 이름 활성화 여부"
  type        = bool
}

# 가용 영역과 서브넷
variable "availability_zones" {
  description = "서브넷 생성 순서를 고정하는 가용 영역 목록"
  type        = list(string)
  nullable    = false

  validation {
    condition = (
      length(var.availability_zones) > 0 &&
      length(distinct(var.availability_zones)) == length(var.availability_zones) &&
      alltrue([for zone in var.availability_zones : try(trimspace(zone) != "", false)])
    )
    error_message = "가용 영역을 빈 값과 중복 없이 하나 이상 지정하세요."
  }
}

variable "public_subnets_cidr" {
  description = "가용 영역 순서에 맞춘 퍼블릭 서브넷 IPv4 CIDR 목록"
  type        = list(string)
  nullable    = false

  validation {
    condition     = length(var.public_subnets_cidr) == length(var.availability_zones)
    error_message = "가용 영역마다 퍼블릭 서브넷 CIDR을 하나씩 지정하세요."
  }
}

variable "private_subnets_cidr" {
  description = "가용 영역 순서에 맞춘 프라이빗 서브넷 IPv4 CIDR 목록"
  type        = list(string)
  nullable    = false

  validation {
    condition     = length(var.private_subnets_cidr) == length(var.availability_zones)
    error_message = "가용 영역마다 프라이빗 서브넷 CIDR을 하나씩 지정하세요."
  }
}

variable "enable_single_nat_gateway" {
  description = "첫 퍼블릭 서브넷에 NAT 게이트웨이를 만들고 모든 프라이빗 서브넷에서 공유할지 여부"
  type        = bool
  default     = false
  nullable    = false
}

# 태그
variable "tags" {
  description = "공통 태그"
  type        = map(string)
}

variable "public_subnet_tags" {
  description = "퍼블릭 서브넷 전용 태그"
  type        = map(string)
  default     = {}
  nullable    = false
}

variable "private_subnet_tags" {
  description = "프라이빗 서브넷 전용 태그"
  type        = map(string)
  default     = {}
  nullable    = false
}
