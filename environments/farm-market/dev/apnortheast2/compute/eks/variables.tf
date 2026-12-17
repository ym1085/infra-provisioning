variable "project_name" {
  description = "리소스 이름과 태그에 사용할 프로젝트"
  type        = string
  nullable    = false

  validation {
    condition     = var.project_name == basename(abspath("${path.root}/../../../.."))
    error_message = "프로젝트 이름이 스택 경로와 일치해야 합니다."
  }
}

variable "env" {
  description = "배포 환경"
  type        = string
  nullable    = false

  validation {
    condition     = var.env == basename(abspath("${path.root}/../../.."))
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
  description = "클러스터를 배치할 AWS 리전"
  type        = string
  nullable    = false

  validation {
    condition     = replace(var.aws_region, "-", "") == basename(abspath("${path.root}/../.."))
    error_message = "AWS 리전이 스택 경로와 일치해야 합니다."
  }
}

# 클러스터와 노드 그룹
variable "clusters" {
  description = "클러스터 키별 네트워크 참조와 관리형 노드 그룹. primary는 기존 단건 출력에 사용할 클러스터다."
  type = map(object({
    primary            = optional(bool, false)
    network_key        = string
    name               = string
    kubernetes_version = string
    service_ipv4_cidr  = string
    node_groups = map(object({
      instance_types = list(string)
      capacity_type  = string
      ami_type       = string
      min_size       = number
      desired_size   = number
      max_size       = number
      taints = optional(map(object({
        value  = optional(string)
        effect = string
      })), {})
    }))
  }))
  nullable = false

  validation {
    condition = (
      length(var.clusters) > 0 &&
      length([for cluster in var.clusters : cluster if cluster.primary]) <= 1 &&
      length(distinct([for cluster in var.clusters : lower(cluster.name)])) == length(var.clusters) &&
      length(distinct([for cluster in var.clusters : cluster.service_ipv4_cidr])) == length(var.clusters)
    )
    error_message = "IAM 역할 충돌을 막기 위해 이름은 대소문자를 무시하고 비교합니다. 이름과 서비스 대역은 중복할 수 없고 기본 클러스터는 최대 하나입니다."
  }

  validation {
    condition = alltrue([
      for key, cluster in var.clusters :
      can(regex("^[a-zA-Z0-9][a-zA-Z0-9_-]*$", key)) && contains(keys(local.networks), cluster.network_key)
    ])
    error_message = "클러스터 키 형식과 같은 환경의 network 출력에 network_key가 존재하는지 확인하세요."
  }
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
