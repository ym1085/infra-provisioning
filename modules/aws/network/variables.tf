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
variable "subnets" {
  description = "가용 영역 키별 영역명, 퍼블릭 및 프라이빗 CIDR, 기존 이름을 유지할 태그 접미사"
  type = map(object({
    availability_zone = string
    public_cidr       = string
    private_cidr      = string
    name_suffix       = string
  }))
  nullable = false

  validation {
    condition = try(
      length(var.subnets) > 0 &&
      length(distinct([for pair in var.subnets : pair.availability_zone])) == length(var.subnets) &&
      length(distinct([for pair in var.subnets : pair.name_suffix])) == length(var.subnets) &&
      alltrue([
        for key, pair in var.subnets :
        trimspace(key) != "" && trimspace(pair.availability_zone) != "" && trimspace(pair.name_suffix) != ""
      ]),
      false
    )
    error_message = "서브넷 쌍을 하나 이상 지정하고 가용 영역과 이름 접미사는 중복 없이 입력하세요."
  }

  validation {
    condition = alltrue([
      for pair in var.subnets : can(cidrnetmask(pair.public_cidr)) && can(cidrnetmask(pair.private_cidr))
    ])
    error_message = "영역별 퍼블릭 및 프라이빗 서브넷에 유효한 IPv4 CIDR을 지정하세요."
  }
}

variable "nat_gateway_zone" {
  description = "공유 NAT 게이트웨이를 배치할 서브넷 맵 키. 생략하면 NAT와 프라이빗 기본 경로를 만들지 않는다."
  type        = string
  default     = null

  validation {
    condition     = var.nat_gateway_zone == null || contains(keys(var.subnets), var.nat_gateway_zone)
    error_message = "NAT 게이트웨이의 영역은 subnets에 정의한 키여야 합니다."
  }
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
