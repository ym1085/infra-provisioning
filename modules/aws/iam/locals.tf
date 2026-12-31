locals {
  role_names = {
    for key, role in var.iam_custom_role : key => "${var.project_name}-${role.name}-${var.env}"
  }

  policy_names = {
    for key, policy in var.iam_custom_policy : key => "${var.project_name}-${policy.name}-${var.env}"
  }

  instance_profile_names = {
    for key, profile in var.iam_instance_profile : key => "${var.project_name}-${profile.name}-${var.env}"
  }

  policies = merge(aws_iam_policy.this, data.aws_iam_policy.managed_policy)
}
