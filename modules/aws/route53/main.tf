#---------------------------------------
# ACM 검증과 서비스 DNS에 사용할 퍼블릭 호스팅 영역 생성
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_zone
#---------------------------------------
resource "aws_route53_zone" "create_route53_zone" {
  for_each = {
    for key, value in var.route53_zone_settings : key => value
    if value.mode == "create"
  }
  name = each.value.name

  tags = merge(var.tags, {
    Name = each.key
  })
}
