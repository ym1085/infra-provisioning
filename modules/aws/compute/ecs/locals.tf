locals {
  containers_by_task = {
    for task_key, task in var.ecs_task_definitions : task_key => [
      for container in task.containers : {
        name   = "${container.name}-${container.env}"
        image  = "${container.image}-${container.env}:${container.version}"
        cpu    = container.cpu
        memory = container.memory

        portMappings = container.port != 0 ? [{
          containerPort = container.port
          hostPort      = container.port
          protocol      = container.protocol
        }] : []

        environment = container.environment
        mountPoints = container.mount_points
        essential   = container.essential

        healthCheck = {
          command  = ["CMD-SHELL", container.health_check.command]
          interval = container.health_check.interval
          timeout  = container.health_check.timeout
          retries  = container.health_check.retries
        }
      }
    ]
  }
}
