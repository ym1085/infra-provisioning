locals {
  repository_names = {
    for key, repository in var.ecr_repository :
    key => "${var.project_name}-${repository.ecr_repository_name}-${var.env}"
  }
}
