locals {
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
  ]...)
}
