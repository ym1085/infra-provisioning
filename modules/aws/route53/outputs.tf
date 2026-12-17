output "route53_zone_id" {
  description = "Route53 Zone ID 맵"
  value = merge(
    { for key, zone in aws_route53_zone.this : key => zone.zone_id },
    { for key, zone in data.aws_route53_zone.import_route53_zone : key => zone.zone_id }
  )
}
