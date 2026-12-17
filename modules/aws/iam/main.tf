#---------------------------------------
# IAM 역할(Role)
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role
#---------------------------------------
resource "aws_iam_role" "this" {
  for_each = var.iam_custom_role

  name        = each.value.name
  description = each.value.description

  assume_role_policy = jsonencode({
    Version   = each.value.version
    Statement = each.value.statement
  })

  tags = merge(var.tags, {
    Name = "${each.value.name}-${each.value.env}"
  })
}

#---------------------------------------
# IAM 정책(Policy)
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_policy
#---------------------------------------
resource "aws_iam_policy" "this" {
  for_each = var.iam_custom_policy

  name        = each.value.name
  description = each.value.description

  policy = jsonencode({
    Version   = each.value.version
    Statement = [each.value.statement]
  })

  tags = merge(var.tags, {
    Name = "${each.value.name}-${each.value.env}"
  })
}

#---------------------------------------
# IAM 역할(Role)에 정책(Policy)을 연결
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment
#---------------------------------------
resource "aws_iam_role_policy_attachment" "this" {
  for_each = var.iam_policy_attachment

  role       = aws_iam_role.this[each.value.role_key].name
  policy_arn = local.policies[each.value.policy_key].arn
}

#---------------------------------------
# EC2 인스턴스 프로파일
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_instance_profile
#---------------------------------------
resource "aws_iam_instance_profile" "this" {
  for_each = var.iam_instance_profile

  name = each.value.name
  role = aws_iam_role.this[each.value.role_key].name
}
