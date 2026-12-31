#---------------------------------------
# 도메인 소유권을 확인해 ACM 인증서 발급
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/acm_certificate
#---------------------------------------
resource "aws_acm_certificate" "create_certificate" {
  for_each = {
    for key, certificate in var.acm_certificate : key => certificate
    if certificate.mode == "create"
  }

  domain_name               = each.value.domain_name
  subject_alternative_names = each.value.subject_alternative_names
  validation_method         = each.value.dns_validate ? "DNS" : "EMAIL"

  lifecycle {
    # ALB가 사용할 새 인증서를 먼저 발급해 교체 중 연결 중단을 방지한다.
    create_before_destroy = true
  }

  tags = merge(var.tags, {
    Name = local.certificate_names[each.key]
  })
}

#---------------------------------------
# 외부 기관에서 발급한 인증서를 ACM에 등록
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/acm_certificate
#---------------------------------------
resource "aws_acm_certificate" "import_certificate" {
  for_each = {
    for key, certificate in var.acm_certificate : key => certificate
    if certificate.mode == "import"
  }

  certificate_body  = each.value.certificate_body
  private_key       = each.value.private_key
  certificate_chain = each.value.certificate_chain

  tags = merge(var.tags, {
    Name = local.certificate_names[each.key]
  })
}

#---------------------------------------
# ACM 도메인 소유권 검증용 CNAME 레코드
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_record
#---------------------------------------
resource "aws_route53_record" "this" {
  for_each = local.acm_validation_records

  name            = each.value[0].name
  type            = each.value[0].type
  ttl             = var.validation_record_ttl
  records         = [each.value[0].record]
  allow_overwrite = true
  zone_id         = var.route_zone_ids[each.value[0].zone_key]
}

#---------------------------------------
# ACM 인증서 발급 완료 대기
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/acm_certificate_validation
#---------------------------------------
resource "aws_acm_certificate_validation" "this" {
  for_each = aws_acm_certificate.create_certificate

  # validation_record_fqdns로 DNS 레코드를 연결하면 인증서를 교체할 때 새로 만든 레코드까지 지워진다.
  certificate_arn = each.value.arn
}
