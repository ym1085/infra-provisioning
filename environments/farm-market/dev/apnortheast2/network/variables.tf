variable "project_name" {
  description = "리소스 이름과 태그에 사용할 프로젝트"
  type        = string
  nullable    = false

  validation {
    condition     = var.project_name == basename(abspath("${path.root}/../../.."))
    error_message = "프로젝트 이름이 스택 경로와 일치해야 합니다."
  }
}

variable "env" {
  description = "배포 환경"
  type        = string
  nullable    = false

  validation {
    condition     = var.env == basename(abspath("${path.root}/../.."))
    error_message = "배포 환경이 스택 경로와 일치해야 합니다."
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

variable "aws_region" {
  description = "네트워크를 배치할 AWS 리전"
  type        = string
  nullable    = false

  validation {
    condition     = replace(var.aws_region, "-", "") == basename(abspath("${path.root}/.."))
    error_message = "AWS 리전이 스택 경로와 일치해야 합니다."
  }
}

variable "tags" {
  description = "프로젝트와 환경에 추가할 공통 태그"
  type        = map(string)
  nullable    = false
}

variable "vpc_cidr" {
  description = "VPC IPv4 대역"
  type        = string
  nullable    = false

  validation {
    condition     = can(cidrnetmask(var.vpc_cidr))
    error_message = "VPC IPv4 대역을 확인하세요."
  }
}

variable "enable_dns_support" {
  description = "VPC DNS 조회 활성화 여부"
  type        = bool
  nullable    = false
}

variable "enable_dns_hostnames" {
  description = "VPC DNS 호스트 이름 활성화 여부"
  type        = bool
  nullable    = false

  validation {
    condition     = !var.enable_dns_hostnames || var.enable_dns_support
    error_message = "호스트 이름을 사용하려면 DNS 조회를 활성화하세요."
  }
}

variable "availability_zones" {
  description = "서브넷을 배치할 가용 영역. 첫 영역에 공유 NAT를 배치한다."
  type        = list(string)
  nullable    = false

  validation {
    condition = (
      length(var.availability_zones) >= 2 &&
      length(distinct(var.availability_zones)) == length(var.availability_zones) &&
      alltrue([for zone in var.availability_zones : can(regex("^${var.aws_region}[a-z]$", zone))])
    )
    error_message = "현재 리전의 가용 영역을 중복 없이 두 곳 이상 지정하세요."
  }
}

variable "public_subnet_cidrs" {
  description = "퍼블릭 서브넷 IPv4 대역. 영역과 같은 순서로 지정한다."
  type        = list(string)
  nullable    = false

  validation {
    condition     = length(var.public_subnet_cidrs) == length(var.availability_zones)
    error_message = "퍼블릭 서브넷과 가용 영역의 수를 맞추세요."
  }
}

variable "private_subnet_cidrs" {
  description = "프라이빗 서브넷 IPv4 대역. 영역과 같은 순서로 지정한다."
  type        = list(string)
  nullable    = false

  validation {
    condition     = length(var.private_subnet_cidrs) == length(var.availability_zones)
    error_message = "프라이빗 서브넷과 가용 영역의 수를 맞추세요."
  }
}

variable "public_subnet_tags" {
  description = "퍼블릭 서브넷 태그"
  type        = map(string)
  nullable    = false
}

variable "private_subnet_tags" {
  description = "프라이빗 서브넷 태그"
  type        = map(string)
  nullable    = false
}

variable "nat_gateway_count" {
  description = "공유 NAT 수. 0이면 프라이빗 인터넷 기본 경로를 생략한다."
  type        = number
  nullable    = false

  validation {
    condition     = contains([0, 1], var.nat_gateway_count)
    error_message = "공유 NAT는 0개 또는 1개만 지정하세요."
  }
}
