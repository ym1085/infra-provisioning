variable "dev_eks_admin_role_arn" {
  description = "개발 계정에서 클러스터 관리를 맡을 기존 IAM 역할 ARN"
  type        = string
  nullable    = false

  validation {
    condition     = startswith(var.dev_eks_admin_role_arn, "arn:aws:iam::${var.dev_aws_account_id}:role/")
    error_message = "개발 계정의 IAM 역할만 클러스터 관리자로 지정할 수 있습니다."
  }
}
