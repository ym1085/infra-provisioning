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

# 클러스터 설정
variable "kubernetes_version" {
  description = "EKS에 사용할 Kubernetes 버전"
  type        = string
  nullable    = false
}

variable "service_ipv4_cidr" {
  description = "VPC와 겹치지 않는 Kubernetes Service IPv4 대역"
  type        = string
  nullable    = false
}

variable "dev_eks_admin_role_arn" {
  description = "개발 계정에서 클러스터 관리를 맡을 기존 IAM 역할 ARN"
  type        = string
  nullable    = false

  validation {
    condition     = startswith(var.dev_eks_admin_role_arn, "arn:aws:iam::${var.dev_aws_account_id}:role/")
    error_message = "개발 계정의 IAM 역할만 클러스터 관리자로 지정할 수 있습니다."
  }
}
