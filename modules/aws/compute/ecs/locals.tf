locals {
  # 기존 CIDR과 고정 ID의 주소는 유지하고, 새 참조에는 생성 전에도 알 수 있는 논리 키를 쓴다.
  security_group_rules = flatten([
    for key, rule in var.ecs_sg_rules : concat(
      [for cidr in rule.cidr_ipv4 : merge(rule, {
        key                          = "${key}__${replace(cidr, "/", "_")}"
        cidr_ipv4                    = cidr
        referenced_security_group_id = null
      })],
      [for id in coalesce(rule.referenced_security_group_id, []) : merge(rule, {
        key                          = "${key}__${id}"
        cidr_ipv4                    = null
        referenced_security_group_id = id
      })],
      [for peer, id in rule.referenced_security_group_ids : merge(rule, {
        key                          = "${key}/sg/${peer}"
        cidr_ipv4                    = null
        referenced_security_group_id = id
      })]
    )
  ])

  ecs_sg_ingress_all = { for rule in local.security_group_rules : rule.key => rule if rule.type == "ingress" }
  ecs_sg_egress_all  = { for rule in local.security_group_rules : rule.key => rule if rule.type == "egress" }

  # ECS Task Definition Container Flat
  task_definition_container_flat = {
    for key, values in var.ecs_task_definitions : key => [
      for container in values.containers : {
        name   = "${container.name}-${container.env}"
        image  = "${container.image}-${container.env}:${container.version}"
        cpu    = container.cpu
        memory = container.memory

        portMappings = container.port != 0 ? [{
          containerPort = container.port
          hostPort      = container.port
          protocol      = container.protocol
        }] : []

        environment = [
          for env_key, env_value in container.env_variables : {
            name  = env_key
            value = env_value
          }
        ]

        mount_points = container.mount_points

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
