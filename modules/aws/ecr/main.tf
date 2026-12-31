#---------------------------------------
# ECR 설정
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecr_repository
#---------------------------------------
resource "aws_ecr_repository" "this" {
  for_each = var.ecr_repository

  name                 = local.repository_names[each.key]
  image_tag_mutability = each.value.ecr_image_tag_mutability
  force_delete         = each.value.ecr_force_delete

  image_scanning_configuration {
    scan_on_push = each.value.ecr_scan_on_push
  }

  tags = merge(var.tags, {
    Name = local.repository_names[each.key]
  })
}
