#---------------------------------------
# EC2 인스턴스에 사용할 AMI 조회
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/ami
#---------------------------------------
data "aws_ami" "amazon_ami" {
  for_each = local.enabled_instances

  most_recent = true
  owners      = [each.value.owners]

  dynamic "filter" {
    for_each = each.value.filter

    content {
      name   = filter.value.name
      values = filter.value.values
    }
  }
}

#---------------------------------------
# EC2 key pair 조회
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/key_pair
#---------------------------------------
data "aws_key_pair" "key_pair" {
  for_each = var.ec2_key_pair

  key_name = each.value.name
}
