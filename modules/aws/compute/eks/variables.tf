# 클러스터 설정
variable "name" {
  description = "클러스터와 전용 IAM 역할에 사용할 이름. 계정 내에서 고유해야 한다."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[a-zA-Z0-9][a-zA-Z0-9_-]{0,54}$", var.name))
    error_message = "노드 그룹 이름의 접미사를 위해 영문 또는 숫자로 시작하는 55자 이내의 이름을 사용하세요."
  }
}

variable "kubernetes_version" {
  description = "대상 리전에서 표준 지원 중인 Kubernetes 버전. 주 버전과 부 버전만 지정한다."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^1[.][0-9]+$", var.kubernetes_version))
    error_message = "Kubernetes 버전은 1.XX 형식으로 입력하세요."
  }
}

variable "tags" {
  description = "프로젝트와 환경 등 공통 태그"
  type        = map(string)
  default     = {}
  nullable    = false
}

# 네트워크
variable "vpc_id" {
  description = "프라이빗 서브넷과 관리자 보안 그룹이 속하는 VPC ID"
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^vpc-([0-9a-f]{8}|[0-9a-f]{17})$", var.vpc_id))
    error_message = "네트워크 스택의 VPC ID를 지정하세요."
  }
}

variable "private_subnet_ids" {
  description = "서로 다른 가용 영역 두 곳 이상에서 클러스터와 노드가 사용할 프라이빗 서브넷 ID"
  type        = set(string)
  nullable    = false

  validation {
    condition = length(var.private_subnet_ids) >= 2 && alltrue([
      for id in var.private_subnet_ids : can(regex("^subnet-([0-9a-f]{8}|[0-9a-f]{17})$", id))
    ])
    error_message = "서로 다른 프라이빗 서브넷 ID를 두 개 이상 지정하세요."
  }
}

variable "service_ipv4_cidr" {
  description = "VPC와 연결망에 겹치지 않는 Kubernetes Service용 RFC 1918 IPv4 대역. 생성 후 변경하면 클러스터가 교체된다."
  type        = string
  nullable    = false

  validation {
    condition = try(
      cidrsubnet(var.service_ipv4_cidr, 0, 0) == var.service_ipv4_cidr &&
      can(regex("^(10[.]|172[.](1[6-9]|2[0-9]|3[01])[.]|192[.]168[.]).*/(1[2-9]|2[0-4])$", var.service_ipv4_cidr)) &&
      # 192.168.0.0/16보다 넓은 대역은 사설 주소 범위를 벗어난다.
      (!startswith(var.service_ipv4_cidr, "192.168.") || tonumber(split("/", var.service_ipv4_cidr)[1]) >= 16),
      false
    )
    error_message = "사설 IPv4 네트워크 주소와 /12부터 /24 사이의 접두사를 지정하세요."
  }
}

# 관리자 접근
variable "admin_role_arn" {
  description = "클러스터 관리자 권한을 부여할 기존 IAM 역할 ARN"
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^arn:aws:iam::[0-9]{12}:role/[a-zA-Z0-9+=,.@_/-]+$", var.admin_role_arn))
    error_message = "IAM 사용자나 임시 세션이 아닌 기존 IAM 역할의 ARN을 지정하세요."
  }
}
