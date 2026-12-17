locals {
  project_name = var.project_name
  env          = var.env
  az_count     = length(var.availability_zones)
}
