output "route53_zone_id" {
  description = "Route53 Zone ID 맵"
  value = merge(
    { for key, zone in aws_route53_zone.this : key => zone.zone_id },
    { for key, zone in data.aws_route53_zone.import_route53_zone : key => zone.zone_id }
  )
}

output "route53_name_servers" {
  description = "새로 만든 영역 키별 네임서버. 도메인 등록 기관에 입력한다."
  value = {
    for key, zone in aws_route53_zone.this : key => zone.name_servers
  }
}
