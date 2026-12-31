output "log_group_names" {
  description = "로그 그룹 키별 이름. compute/ecs가 log_group_key로 조회한다."
  value = {
    for key, log_group in aws_cloudwatch_log_group.this : key => log_group.name
  }
}
