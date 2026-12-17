#---------------------------------------
# 도메인 소유권을 확인해 ACM 인증서 발급
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/acm_certificate
#---------------------------------------
resource "aws_acm_certificate" "create_certificate" {
  for_each = {
    for key, value in var.acm_certificate : key => value
    if value.mode == "create"
  }

  domain_name               = each.value.domain_name
  subject_alternative_names = [each.value.subject_alternative_names]
  validation_method         = each.value.dns_validate ? "DNS" : "EMAIL"

  lifecycle {
    # ALB가 사용할 새 인증서를 먼저 발급해 교체 중 연결 중단을 방지한다.
    create_before_destroy = true
  }

  tags = merge(var.tags, {
    Name = "${each.key}-${each.value.env}"
  })
}

#---------------------------------------
# 외부 기관에서 발급한 인증서를 ACM에 등록
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/acm_certificate
#---------------------------------------
resource "aws_acm_certificate" "import_certificate" {
  for_each = {
    for key, value in var.acm_certificate : key => value
    if value.mode == "import"
  }

  domain_name       = each.value.domain_name
  certificate_body  = each.value.certificate_body
  private_key       = each.value.private_key
  certificate_chain = each.value.certificate_chain

  tags = merge(var.tags, {
    Name = "${each.key}-${each.value.env}"
  })
}

#---------------------------------------
# ACM 도메인 소유권 검증용 CNAME 레코드
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_record
#---------------------------------------
resource "aws_route53_record" "acm_validation_record" {
  for_each = local.acm_validation_records

  name            = each.value.name
  type            = each.value.type
  ttl             = 300
  records         = [each.value.record]
  allow_overwrite = true
  zone_id         = var.route_zone_ids[each.value.zone]

  depends_on = [aws_acm_certificate.create_certificate]
}
