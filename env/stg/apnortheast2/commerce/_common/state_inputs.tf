variable "terraform_state_bucket_name" {
  description = "환경 접미사를 제외한 기존 commerce state 버킷 이름"
  type        = string
  nullable    = false

  validation {
    condition = (
      var.env == "stg" &&
      var.project_name == "commerce" &&
      var.terraform_state_bucket_name == "commerce-terraform-tfstate-apnortheast2"
    )
    error_message = "원격 state는 기존 stg 환경의 commerce 버킷과 프로젝트만 참조할 수 있습니다."
  }
}
