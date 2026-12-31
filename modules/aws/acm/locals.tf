locals {
  certificate_names = {
    for key in keys(var.acm_certificate) : key => "${var.project_name}-${key}-${var.env}"
  }

  acm_validation_records = merge([
    for cert_key, cert in aws_acm_certificate.create_certificate : {
      for validation in cert.domain_validation_options :
      "${cert_key}-${validation.domain_name}" => {
        zone   = cert_key
        name   = validation.resource_record_name
        type   = validation.resource_record_type
        record = validation.resource_record_value
      }
    }
    # 이메일로 확인하는 인증서는 DNS 레코드를 만들지 않는다.
    if var.acm_certificate[cert_key].dns_validate
  ]...)
}
