#---------------------------------------
# IAM 역할(Role)
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role
#---------------------------------------
resource "aws_iam_role" "this" {
  for_each = var.iam_custom_role

  name        = local.role_names[each.key]
  description = each.value.description

  # 적지 않은 조건은 정책에서 뺀다.
  assume_role_policy = jsonencode({
    Version = each.value.version

    Statement = {
      for name, value in each.value.statement : name => value
      if value != null
    }
  })

  tags = merge(var.tags, {
    Name = local.role_names[each.key]
  })
}

#---------------------------------------
# IAM 정책(Policy)
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_policy
#---------------------------------------
resource "aws_iam_policy" "this" {
  for_each = var.iam_custom_policy

  name        = local.policy_names[each.key]
  description = each.value.description

  # 적지 않은 조건은 정책에서 뺀다.
  policy = jsonencode({
    Version = each.value.version

    Statement = [
      for statement in each.value.statements : {
        for name, value in statement : name => value
        if value != null
      }
    ]
  })

  tags = merge(var.tags, {
    Name = local.policy_names[each.key]
  })
}

#---------------------------------------
# IAM 역할(Role)에 정책(Policy)을 연결
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment
#---------------------------------------
resource "aws_iam_role_policy_attachment" "this" {
  # 입력 키의 이름만 바꿀 때 권한이 끊기지 않도록 역할과 정책의 키로 구분한다.
  for_each = {
    for item in var.iam_policy_attachment : "${item.role_key}/${item.policy_key}" => item
  }

  role       = aws_iam_role.this[each.value.role_key].name
  policy_arn = local.policies[each.value.policy_key].arn
}

#---------------------------------------
# 역할마다 지정한 비밀값만 읽도록 허용하는 정책
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy
#---------------------------------------
resource "aws_iam_role_policy" "this" {
  for_each = var.secret_access

  name = "${local.role_names[each.key]}-secrets-read"
  role = aws_iam_role.this[each.key].id

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [{
      Sid      = "ReadSecrets"
      Effect   = "Allow"
      Action   = ["secretsmanager:GetSecretValue"]
      Resource = [for secret_key in each.value : var.secret_arns[secret_key]]
    }]
  })
}

#---------------------------------------
# EC2 인스턴스 프로파일
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_instance_profile
#---------------------------------------
resource "aws_iam_instance_profile" "this" {
  for_each = var.iam_instance_profile

  name = local.instance_profile_names[each.key]
  role = aws_iam_role.this[each.value.role_key].name

  tags = merge(var.tags, {
    Name = local.instance_profile_names[each.key]
  })
}
