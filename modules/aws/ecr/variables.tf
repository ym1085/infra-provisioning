# 프로젝트
variable "project_name" {
  description = "자원 이름에 사용할 프로젝트명"
  type        = string
}

variable "env" {
  description = "자원 이름에 사용할 환경명"
  type        = string
}

# ECR 설정
# ECR 리포지토리 생성
variable "ecr_repository" {
  description = "컨테이너 이미지를 저장할 ECR 리포지토리 설정"
  type = map(object({
    ecr_repository_name      = string
    ecr_image_tag_mutability = string
    ecr_scan_on_push         = bool
    ecr_force_delete         = bool
  }))
}

# 공통 태그 설정
variable "tags" {
  description = "공통 태그 설정"
  type        = map(string)
}
