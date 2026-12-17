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

# VPC와 가용 영역별 서브넷
variable "networks" {
  description = "VPC 키별 대역과 서브넷 쌍. primary는 기존 이름과 단건 출력을 유지할 네트워크에만 지정한다."
  type = map(object({
    primary          = optional(bool, false)
    vpc_cidr         = string
    nat_gateway_zone = optional(string)
    subnets = map(object({
      public_cidr  = string
      private_cidr = string
      name_suffix  = string
    }))
  }))
  nullable = false

  validation {
    condition = (
      length(var.networks) > 0 &&
      length([for network in var.networks : network if network.primary]) <= 1
    )
    error_message = "네트워크를 하나 이상 지정하고 primary는 한 곳에만 설정하세요."
  }

  validation {
    condition = alltrue([
      for key, network in var.networks :
      trimspace(key) != "" && can(cidrnetmask(network.vpc_cidr)) &&
      alltrue([for zone in keys(network.subnets) : can(regex("^[a-z]$", zone))])
    ])
    error_message = "네트워크 이름, VPC IPv4 대역과 가용 영역 접미사(소문자 한 글자)를 확인하세요."
  }
}
