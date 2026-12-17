#---------------------------------------
# Route53 Zone 조회
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/route53_zone
#---------------------------------------
data "aws_route53_zone" "import_route53_zone" {
  for_each = {
    for key, zone in var.route53_zone_settings : key => zone
    if zone.mode == "import"
  }
  name         = each.value.name
  private_zone = false
}
