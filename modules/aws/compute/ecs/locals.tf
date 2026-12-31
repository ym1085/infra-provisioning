locals {
  cluster_names = {
    for key, cluster in var.ecs_cluster : key => "${var.project_name}-${cluster.cluster_name}-${var.env}"
  }

  task_families = {
    for key, task in var.ecs_task_definitions : key => "${var.project_name}-${task.task_family}-${var.env}"
  }

  service_names = {
    for key, service in var.ecs_service : key => "${var.project_name}-${service.service_name}-${var.env}"
  }

  autoscaling_services = {
    for key, service in var.ecs_service : key => service
    if service.autoscaling != null
  }
}
