# 기존 배포 주소를 보존한다. Terraform 이전 주소에는 변수를 사용할 수 없다.
moved {
  from = aws_lb.alb
  to   = aws_lb.this
}

moved {
  from = aws_lb_listener.alb_listener
  to   = aws_lb_listener.this
}

moved {
  from = aws_lb_listener_rule.alb_listener_rule
  to   = aws_lb_listener_rule.this
}

moved {
  from = aws_lb_target_group.target_group
  to   = aws_lb_target_group.this
}
