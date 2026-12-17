locals {
  policies = merge(aws_iam_policy.this, data.aws_iam_policy.managed_policy)
}
