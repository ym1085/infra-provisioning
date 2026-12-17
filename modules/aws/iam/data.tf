#---------------------------------------
# IAM 관리형 정책 조회
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy
#---------------------------------------
data "aws_iam_policy" "managed_policy" {
  for_each = var.iam_managed_policy
  arn      = each.value.arn
}
