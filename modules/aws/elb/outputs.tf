output "alb_arns" {
  description = "생성된 N개의 ALB의 ARN 반환"
  value = {
    for key, value in aws_lb.this : key => value.arn
  }
}

output "alb_dns_names" {
  description = "생성된 N개의 ALB의 DNS 반환"
  value = {
    for key, value in aws_lb.this : key => value.dns_name
  }
}

output "alb_target_group_arn" {
  description = "리스너에 연결한 대상 그룹 키별 ARN"

  # ECS 서비스가 대상 그룹의 리스너 연결보다 먼저 생성되지 않도록 한다.
  depends_on = [aws_lb_listener.this, aws_lb_listener_rule.this]

  value = {
    for key, value in aws_lb_target_group.this : key => value.arn
  }
}

output "alb_listener_arn" {
  description = "생성된 N개의 ALB의 listener ARN 반환"
  value = {
    for key, value in aws_lb_listener.this : key => value.arn
  }
}
