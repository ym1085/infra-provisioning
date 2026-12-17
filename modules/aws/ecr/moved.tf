# 기존 배포 주소를 보존한다. Terraform 이전 주소에는 변수를 사용할 수 없다.
moved {
  from = aws_ecr_repository.ecr_repository
  to   = aws_ecr_repository.this
}
