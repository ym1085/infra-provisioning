#---------------------------------------
# EC2 인스턴스
# Docs: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/instance
#---------------------------------------
resource "aws_instance" "this" {
  for_each = local.enabled_instances

  ami           = data.aws_ami.amazon_ami[each.key].id
  instance_type = each.value.instance_type
  iam_instance_profile = each.value.iam_instance_profile == null ? null : (
    var.iam_instance_profile[each.value.iam_instance_profile].name
  )

  private_ip = each.value.private_ip
  subnet_id  = local.subnet_ids_by_type[each.value.subnet_type][each.value.availability_zone]

  associate_public_ip_address = each.value.associate_public_ip_address
  disable_api_termination     = each.value.disable_api_termination

  key_name = each.value.key_pair_name != null ? data.aws_key_pair.key_pair[each.value.key_pair_name].key_name : null

  vpc_security_group_ids = [var.security_group_ids[each.value.security_group_key]]

  user_data = try(trimspace(each.value.script_file_name), "") != "" ? (
    file("${path.module}/script/${each.value.script_file_name}")
  ) : null

  dynamic "root_block_device" {
    for_each = each.value.root_block_device[*]

    content {
      volume_type           = root_block_device.value.volume_type
      volume_size           = root_block_device.value.volume_size
      delete_on_termination = root_block_device.value.delete_on_termination
      encrypted             = root_block_device.value.encrypted
    }
  }

  lifecycle {
    create_before_destroy = true
    ignore_changes        = all
  }

  tags = merge(var.tags, {
    Name = "${each.value.instance_name}-${each.value.env}"
  })
}
