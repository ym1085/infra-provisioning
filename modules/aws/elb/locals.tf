locals {
  alb_names = {
    for key, load_balancer in var.alb : key => "${var.project_name}-${load_balancer.name}-${var.env}"
  }

  listener_names = {
    for key, listener in var.alb_listener : key => "${var.project_name}-${listener.name}-${var.env}"
  }

  target_group_names = {
    for key, target_group in var.target_group : key => "${var.project_name}-${target_group.name}-${var.env}"
  }
}
