mock_provider "aws" {
  override_during = plan

  mock_resource "aws_ecs_task_definition" {
    defaults = {
      arn = "arn:aws:ecs:us-east-1:000000000000:task-definition/example:1"
    }
  }
}

variables {
  public_subnet_ids  = []
  private_subnet_ids = ["subnet-00000000000000001"]
  tags               = {}

  ecs_cluster = {
    web = { cluster_name = "frontend", env = "dev" }
    api = { cluster_name = "backend", env = "dev" }
  }

  security_group_ids = { tasks = "sg-00000000000000001" }

  ecs_task_role_arn      = "arn:aws:iam::000000000000:role/example-task"
  ecs_task_exec_role_arn = "arn:aws:iam::000000000000:role/example-execution"

  ecs_task_definitions = {
    app = {
      network_mode            = "awsvpc"
      launch_type             = "FARGATE"
      task_total_cpu          = "256"
      task_total_memory       = "512"
      operating_system_family = "LINUX"
      cpu_architecture        = "X86_64"
      task_family             = "app"
      env                     = "dev"
      volume                  = { name = "shared" }
      ephemeral_storage       = 21
      containers = [{
        name         = "app"
        image        = "example"
        version      = "1"
        cpu          = 256
        memory       = 512
        port         = 8080
        protocol     = "tcp"
        essential    = true
        environment  = []
        mount_points = []
        health_check = { command = "true", interval = 30, timeout = 5, retries = 3 }
        env          = "dev"
      }]
    }
  }

  ecs_service = {
    for service, cluster in { storefront = "web", orders = "api" } : service => {
      cluster_key                        = cluster
      service_name                       = service
      subnets                            = "private"
      launch_type                        = "FARGATE"
      desired_count                      = 1
      container_name                     = "app"
      container_port                     = 8080
      task_definition_key                = "app"
      env                                = "dev"
      health_check_grace_period_sec      = 30
      assign_public_ip                   = false
      target_group_key                   = service
      security_group_key                 = "tasks"
      deployment_circuit_breaker         = false
    }
  }

  alb_tg_arn = {
    storefront = "arn:aws:elasticloadbalancing:us-east-1:000000000000:targetgroup/storefront/0000000000000001"
    orders     = "arn:aws:elasticloadbalancing:us-east-1:000000000000:targetgroup/orders/0000000000000002"
  }
  ecs_appautoscaling_target        = {}
  ecs_appautoscaling_target_policy = {}
  ecs_cpu_scale_out_alert          = {}
}

run "services_use_cluster_keys" {
  command = plan

  assert {
    condition = (
      aws_ecs_service.this["storefront"].cluster == "frontend-dev" &&
      aws_ecs_service.this["orders"].cluster == "backend-dev"
    )
    error_message = "각 서비스는 cluster_key가 가리키는 클러스터에 연결되어야 합니다."
  }
}

run "reject_unknown_cluster_key" {
  command = plan

  variables {
    ecs_cluster = { web = { cluster_name = "frontend", env = "dev" } }
  }

  expect_failures = [var.ecs_service]
}

run "reject_foreign_cluster_environment" {
  command = plan

  variables {
    ecs_cluster = {
      web = { cluster_name = "frontend", env = "dev" }
      api = { cluster_name = "backend", env = "prod" }
    }
  }

  expect_failures = [var.ecs_service]
}

run "reject_foreign_task_environment" {
  command = plan

  variables {
    ecs_task_definitions = {
      app = merge(var.ecs_task_definitions.app, {
        env        = "other"
        containers = [merge(var.ecs_task_definitions.app.containers[0], { env = "other" })]
      })
    }
  }

  expect_failures = [var.ecs_service]
}

run "reject_foreign_container_environment" {
  command = plan

  variables {
    ecs_task_definitions = {
      app = merge(var.ecs_task_definitions.app, {
        containers = [merge(var.ecs_task_definitions.app.containers[0], { env = "other" })]
      })
    }
  }

  expect_failures = [var.ecs_task_definitions]
}

run "reject_invalid_subnet_type" {
  command = plan

  variables {
    ecs_service = { orders = merge(var.ecs_service.orders, { subnets = "other" }) }
  }

  expect_failures = [var.ecs_service]
}
