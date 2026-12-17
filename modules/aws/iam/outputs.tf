output "iam_role_ids" {
  description = "설정 키별 IAM 역할 ID"
  value = {
    for key, role in aws_iam_role.this : key => role.id
  }
}

output "iam_role_names" {
  description = "설정 키별 IAM 역할 이름"
  value = {
    for key, role in aws_iam_role.this : key => role.name
  }
}

output "iam_role_arns" {
  description = "설정 키별 IAM 역할 ARN"
  value = {
    for key, role in aws_iam_role.this : key => role.arn
  }
}

output "iam_policy_ids" {
  description = "설정 키별 IAM 정책 ID"
  value = {
    for key, policy in local.policies : key => policy.id
  }
}

output "iam_policy_names" {
  description = "설정 키별 IAM 정책 이름"
  value = {
    for key, policy in local.policies : key => policy.name
  }
}

output "iam_policy_arns" {
  description = "설정 키별 IAM 정책 ARN"
  value = {
    for key, policy in local.policies : key => policy.arn
  }
}

output "iam_instance_profile" {
  description = "인스턴스 프로파일 이름별 IAM 프로파일 정보"
  value = {
    for key, profile in aws_iam_instance_profile.this :
    profile.name => profile
  }
}
