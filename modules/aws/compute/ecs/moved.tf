# 기존 배포 주소를 보존한다. Terraform 이전 주소에는 변수를 사용할 수 없다.
moved {
  from = aws_ecs_cluster.ecs_cluster
  to   = aws_ecs_cluster.this
}

moved {
  from = aws_ecs_task_definition.ecs_task_definition
  to   = aws_ecs_task_definition.this
}

moved {
  from = aws_ecs_service.ecs_service
  to   = aws_ecs_service.this
}

moved {
  from = aws_appautoscaling_target.ecs_target
  to   = aws_appautoscaling_target.this
}

moved {
  from = aws_appautoscaling_policy.ecs_policy_scale_out
  to   = aws_appautoscaling_policy.this
}

moved {
  from = aws_cloudwatch_metric_alarm.ecs_cpu_scale_out_alert
  to   = aws_cloudwatch_metric_alarm.this
}
