#---------------------------------------
# 앱 로그를 보관하는 CloudWatch 로그 그룹
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_log_group
#---------------------------------------
resource "aws_cloudwatch_log_group" "this" {
  for_each = var.log_group

  name              = local.log_group_names[each.key]
  retention_in_days = each.value.retention_in_days

  tags = merge(var.tags, {
    Name = local.log_group_names[each.key]
  })
}
