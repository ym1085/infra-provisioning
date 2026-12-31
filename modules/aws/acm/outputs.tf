output "acm_certificate_arns" {
  description = "인증서 키별 ARN. 새로 발급하는 인증서는 발급이 끝난 뒤 반환한다."
  value = merge(
    { for key, validation in aws_acm_certificate_validation.this : key => validation.certificate_arn },
    { for key, certificate in aws_acm_certificate.import_certificate : key => certificate.arn }
  )
}
