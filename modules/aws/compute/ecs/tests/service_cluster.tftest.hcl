mock_provider "aws" {
  override_during = plan

  mock_resource "aws_ecs_task_definition" {
    defaults = {
      arn = "arn:aws:ecs:us-east-1:000000000000:task-definition/example:1"
    }
  }

  mock_data "aws_region" {
    defaults = {
      region = "us-east-1"
    }
  }
}

variables {
  project_name = "sample"
  env          = "dev"
  tags         = {}

  public_subnet_ids  = []
  private_subnet_ids = ["subnet-00000000000000001"]
  security_group_ids = { tasks = "sg-00000000000000001" }

  task_role_arns      = { app = "arn:aws:iam::000000000000:role/example-task" }
  execution_role_arns = { app = "arn:aws:iam::000000000000:role/example-execution" }

  repository_urls = { app = "000000000000.dkr.ecr.us-east-1.amazonaws.com/sample-app-dev" }
  log_group_names = { app = "/ecs/sample-app-dev" }

  secret_value_arns = {
    "database/password" = "arn:aws:secretsmanager:us-east-1:000000000000:secret:sample-AbCdEf:password::"
  }

  ecs_cluster = {
    web = { cluster_name = "frontend" }
    api = { cluster_name = "backend" }
  }

  ecs_task_definitions = {
    app = {
      network_mode            = "awsvpc"
      launch_type             = "FARGATE"
      task_total_cpu          = "256"
      task_total_memory       = "512"
      operating_system_family = "LINUX"
      cpu_architecture        = "X86_64"
      task_family             = "app"
      task_role_key           = "app"
      execution_role_key      = "app"
      ephemeral_storage       = 21

      containers = {
        app = {
          repository_key = "app"
          version        = "1"
          cpu            = 256
          memory         = 512
          port           = 8080
          protocol       = "tcp"
          essential      = true
          environment    = []
          secret_keys    = { DB_PASSWORD = "database/password" }
          log_group_key  = "app"
          mount_points   = []

          health_check = {
            command  = "true"
            interval = 30
            timeout  = 5
            retries  = 3
          }
        }
      }
    }
  }

  ecs_service = {
    for service, cluster in { storefront = "web", orders = "api" } : service => {
      cluster_key                        = cluster
      service_name                       = service
      subnets                            = "private"
      desired_count                      = 1
      container_key                      = "app"
      task_definition_key                = "app"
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
}

run "services_use_cluster_keys" {
  command = plan

  assert {
    condition = (
      aws_ecs_service.this["storefront"].cluster == "sample-frontend-dev" &&
      aws_ecs_service.this["orders"].cluster == "sample-backend-dev"
    )
    error_message = "각 서비스는 cluster_key가 가리키는 클러스터에 연결되어야 합니다."
  }
}

run "container_uses_one_secret_value_and_log_group" {
  command = plan

  assert {
    condition = (
      jsondecode(aws_ecs_task_definition.this["app"].container_definitions)[0].secrets[0].name == "DB_PASSWORD" &&
      jsondecode(aws_ecs_task_definition.this["app"].container_definitions)[0].secrets[0].valueFrom ==
      "arn:aws:secretsmanager:us-east-1:000000000000:secret:sample-AbCdEf:password::"
    )
    error_message = "컨테이너는 secret_keys가 가리키는 비밀값 한 항목만 받아야 합니다."
  }

  assert {
    condition = (
      jsondecode(aws_ecs_task_definition.this["app"].container_definitions)[0].logConfiguration.options ==
      {
        awslogs-group         = "/ecs/sample-app-dev"
        awslogs-region        = "us-east-1"
        awslogs-stream-prefix = "app"
      }
    )
    error_message = "컨테이너 로그는 log_group_key가 가리키는 로그 그룹으로 보내야 합니다."
  }
}

run "load_balancer_uses_container_port" {
  command = plan

  assert {
    condition = (
      one(aws_ecs_service.this["orders"].load_balancer).container_name == "app" &&
      one(aws_ecs_service.this["orders"].load_balancer).container_port == 8080
    )
    error_message = "로드 밸런서는 태스크 정의에 적은 컨테이너 이름과 포트를 사용해야 합니다."
  }
}

run "service_without_load_balancer" {
  command = plan

  variables {
    ecs_service = {
      worker = merge(var.ecs_service.orders, {
        target_group_key              = null
        container_key                 = null
        health_check_grace_period_sec = null
      })
    }
  }

  assert {
    condition     = length(aws_ecs_service.this["worker"].load_balancer) == 0
    error_message = "대상 그룹을 생략한 서비스는 로드 밸런서에 연결하지 않아야 합니다."
  }
}

run "circuit_breaker_follows_each_service" {
  command = plan

  variables {
    ecs_service = merge(var.ecs_service, {
      orders = merge(var.ecs_service.orders, {
        deployment_circuit_breaker = true
      })
    })
  }

  assert {
    condition = (
      aws_ecs_service.this["orders"].deployment_circuit_breaker[0].enable == true &&
      aws_ecs_service.this["orders"].deployment_circuit_breaker[0].rollback == true
    )
    error_message = "자동 되돌리기를 켠 서비스는 실패한 배포를 이전 버전으로 되돌려야 합니다."
  }

  assert {
    condition = (
      aws_ecs_service.this["storefront"].deployment_circuit_breaker[0].enable == false &&
      aws_ecs_service.this["storefront"].deployment_circuit_breaker[0].rollback == false
    )
    error_message = "자동 되돌리기를 끈 서비스에는 꺼짐 값을 적어야 합니다."
  }
}

run "autoscaling_only_for_selected_service" {
  command = plan

  variables {
    ecs_service = merge(var.ecs_service, {
      orders = merge(var.ecs_service.orders, {
        autoscaling = {
          min_capacity       = 1
          max_capacity       = 4
          cpu_target_percent = 60
        }
      })
    })
  }

  assert {
    condition = (
      keys(aws_appautoscaling_target.this) == ["orders"] &&
      aws_appautoscaling_target.this["orders"].resource_id == "service/sample-backend-dev/sample-orders-dev" &&
      aws_appautoscaling_target.this["orders"].min_capacity == 1 &&
      aws_appautoscaling_target.this["orders"].max_capacity == 4
    )
    error_message = "autoscaling을 지정한 서비스만 입력한 범위로 조정해야 합니다."
  }

  assert {
    condition = (
      aws_appautoscaling_policy.this["orders"].target_tracking_scaling_policy_configuration[0].target_value == 60
    )
    error_message = "자동 확장 정책은 입력한 목표 CPU 사용률을 사용해야 합니다."
  }
}

run "ephemeral_storage_can_be_omitted" {
  command = plan

  variables {
    ecs_task_definitions = {
      app = merge(var.ecs_task_definitions.app, {
        ephemeral_storage = null
      })
    }
  }

  assert {
    condition     = length(aws_ecs_task_definition.this["app"].ephemeral_storage) == 0
    error_message = "임시 저장 공간을 생략하면 Fargate 기본값을 사용해야 합니다."
  }
}

run "reject_unsupported_network_mode" {
  command = plan

  variables {
    ecs_task_definitions = {
      app = merge(var.ecs_task_definitions.app, {
        network_mode = "bridge"
      })
    }
  }

  expect_failures = [var.ecs_task_definitions]
}

run "reject_unknown_volume" {
  command = plan

  variables {
    ecs_task_definitions = {
      app = merge(var.ecs_task_definitions.app, {
        containers = {
          app = merge(var.ecs_task_definitions.app.containers.app, {
            mount_points = [{
              sourceVolume  = "missing"
              containerPath = "/data"
              readOnly      = false
            }]
          })
        }
      })
    }
  }

  expect_failures = [var.ecs_task_definitions]
}

run "reject_load_balancer_without_container_port" {
  command = plan

  variables {
    ecs_task_definitions = {
      app = merge(var.ecs_task_definitions.app, {
        containers = {
          app = merge(var.ecs_task_definitions.app.containers.app, {
            port = 0
          })
        }
      })
    }
  }

  expect_failures = [var.ecs_service]
}

run "reject_unknown_cluster_key" {
  command = plan

  variables {
    ecs_cluster = { web = { cluster_name = "frontend" } }
  }

  expect_failures = [var.ecs_service]
}

run "reject_unknown_container_key" {
  command = plan

  variables {
    ecs_service = {
      orders = merge(var.ecs_service.orders, {
        container_key = "missing"
      })
    }
  }

  expect_failures = [var.ecs_service]
}

run "reject_unknown_secret_key" {
  command = plan

  variables {
    secret_value_arns = {}
  }

  expect_failures = [var.ecs_task_definitions]
}

run "reject_reversed_autoscaling_range" {
  command = plan

  variables {
    ecs_service = {
      orders = merge(var.ecs_service.orders, {
        autoscaling = {
          min_capacity       = 5
          max_capacity       = 4
          cpu_target_percent = 60
        }
      })
    }
  }

  expect_failures = [var.ecs_service]
}

run "reject_invalid_subnet_type" {
  command = plan

  variables {
    ecs_service = { orders = merge(var.ecs_service.orders, { subnets = "other" }) }
  }

  expect_failures = [var.ecs_service]
}
