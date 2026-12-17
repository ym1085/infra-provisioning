output "security_group_ids" {
  description = "EC2, ECS, ALB에 전달할 그룹 키별 ID"
  value       = local.security_group_ids
}
