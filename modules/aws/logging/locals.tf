locals {
  log_group_names = {
    for key, log_group in var.log_group : key => "${var.project_name}-${log_group.name}-${var.env}"
  }
}
