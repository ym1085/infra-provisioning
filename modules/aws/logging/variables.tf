# 프로젝트
variable "project_name" {
  description = "자원 이름에 사용할 프로젝트명"
  type        = string
}

variable "env" {
  description = "자원 이름에 사용할 환경명"
  type        = string
}

# 로그 그룹 설정
variable "log_group" {
  description = "로그 그룹 키별 용도 이름과 보관 일수. 보관 일수가 0이면 로그를 지우지 않는다."
  type = map(object({
    name              = string
    retention_in_days = number
  }))
}

# 공통 태그 설정
variable "tags" {
  description = "공통 태그 설정"
  type        = map(string)
}
