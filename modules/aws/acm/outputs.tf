output "acm_certificate_arns" {
  description = "ACM 인증서 ARN 목록 반환"
  value = merge(
    { for key, certificate in aws_acm_certificate.create_certificate : key => certificate.arn },
    { for key, certificate in aws_acm_certificate.import_certificate : key => certificate.arn }
  )
}
