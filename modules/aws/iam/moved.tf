# 기존 배포 주소를 보존한다. Terraform 이전 주소에는 변수를 사용할 수 없다.
moved {
  from = aws_iam_role.custom_role
  to   = aws_iam_role.this
}

moved {
  from = aws_iam_policy.custom_policy
  to   = aws_iam_policy.this
}

moved {
  from = aws_iam_role_policy_attachment.role_policy_attachment
  to   = aws_iam_role_policy_attachment.this
}

moved {
  from = aws_iam_instance_profile.ec2_iam_instance_profile
  to   = aws_iam_instance_profile.this
}
