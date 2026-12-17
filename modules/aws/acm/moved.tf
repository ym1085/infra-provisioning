# 기존 배포 주소를 보존한다. Terraform 이전 주소에는 변수를 사용할 수 없다.
moved {
  from = aws_route53_record.acm_validation_record
  to   = aws_route53_record.this
}
