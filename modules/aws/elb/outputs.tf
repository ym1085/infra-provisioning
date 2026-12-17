output "alb_arns" {
  description = "로드 밸런서 키별 ARN"
  value = {
    for key, load_balancer in aws_lb.this : key => load_balancer.arn
  }
}

output "alb_dns_names" {
  description = "로드 밸런서 키별 DNS 이름"
  value = {
    for key, load_balancer in aws_lb.this : key => load_balancer.dns_name
  }
}

output "alb_target_group_arn" {
  description = "리스너에 연결한 대상 그룹 키별 ARN"

  # ECS 서비스가 대상 그룹의 리스너 연결보다 먼저 생성되지 않도록 한다.
  depends_on = [aws_lb_listener.this, aws_lb_listener_rule.this]

  value = {
    for key, target_group in aws_lb_target_group.this : key => target_group.arn
  }
}

output "alb_listener_arn" {
  description = "리스너 키별 ARN"
  value = {
    for key, listener in aws_lb_listener.this : key => listener.arn
  }
}
