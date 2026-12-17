# ECS 서비스

클러스터와 태스크 정의, 서비스를 구성하고 CPU 경보에 따라 태스크 수를 늘리는 정책을 관리한다.

- 서비스의 `cluster_key`에는 `ecs_cluster`의 맵 키를 지정한다. 이전 호출의 `ecs_service[*].cluster_name`을 해당 키로 바꾸고 기존 서비스 키는 유지한다.
- 서비스는 `task_definition_key`와 `target_group_key`로 태스크 정의와 대상 그룹을 선택한다. 컨테이너의 `environment`는 이름과 값의 목록이다.
- 같은 환경의 서브넷 ID와 ALB 대상 그룹 ARN 맵을 전달한다. 한 번의 모듈 호출에 포함된 모든 태스크 정의는 `ecs_task_role_arn`과 `ecs_task_exec_role_arn`을 공유한다.
- 생성 후에는 `container_definitions`, `desired_count`, `load_balancer`의 변경을 무시한다. 이미지, 태스크 수, 트래픽 경로를 바꿀 때는 배포 도구와 오토 스케일링 설정도 확인한다.
- 공통 보안 그룹의 `security_group_ids` 출력을 전달하고 각 항목의 `security_group_key`로 연결한다.

<!-- BEGIN_TF_DOCS -->
## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_appautoscaling_policy.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/appautoscaling_policy) | resource |
| [aws_appautoscaling_target.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/appautoscaling_target) | resource |
| [aws_cloudwatch_metric_alarm.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_metric_alarm) | resource |
| [aws_ecs_cluster.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_cluster) | resource |
| [aws_ecs_service.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_service) | resource |
| [aws_ecs_task_definition.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_task_definition) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_alb_tg_arn"></a> [alb\_tg\_arn](#input\_alb\_tg\_arn) | ECS 서비스에 연결할 ALB 대상 그룹 ARN | `map(string)` | n/a | yes |
| <a name="input_ecs_appautoscaling_target"></a> [ecs\_appautoscaling\_target](#input\_ecs\_appautoscaling\_target) | ECS Auto Scaling Target 설정 | <pre>map(object({<br/>    min_capacity       = number # 최소 Task 2개가 항상 실행되도록 설정<br/>    max_capacity       = number # 최대 Task 6개까지 증가 할 수 있도록 설정<br/>    resource_id        = string # AG를 적용할 대상 리소스 지정, 여기서는 ECS 서비스 ARN 형식의 일부 기재<br/>    scalable_dimension = string # 조정할 수 있는 AWS 리소스의 특정 속성을 지정하는 필드<br/>    service_namespace  = string<br/>    cluster_name       = string # AG가 어떤 ecs cluster에 매핑되는지 ecs cluster의 이름 지정<br/>    service_name       = string # AG가 어떤 ecs service에 매핑되는지 ecs service의 이름 지정<br/>  }))</pre> | n/a | yes |
| <a name="input_ecs_appautoscaling_target_policy"></a> [ecs\_appautoscaling\_target\_policy](#input\_ecs\_appautoscaling\_target\_policy) | ECS Auto Scaling Target Policy 설정 | <pre>map(object({<br/>    scale_out = object({<br/>      name        = string<br/>      policy_type = string<br/>      step_scaling_policy_conf = object({<br/>        adjustment_type         = string<br/>        cooldown                = number<br/>        metric_aggregation_type = string<br/>        step_adjustment = map(object({<br/>          metric_interval_lower_bound = number<br/>          metric_interval_upper_bound = optional(number)<br/>          scaling_adjustment          = number<br/>        }))<br/>      })<br/>    })<br/>  }))</pre> | n/a | yes |
| <a name="input_ecs_cluster"></a> [ecs\_cluster](#input\_ecs\_cluster) | 클러스터 키별 AWS 이름과 환경. 서비스는 이 맵의 키로 연결한다. | <pre>map(object({<br/>    cluster_name = string<br/>    env          = string<br/>  }))</pre> | n/a | yes |
| <a name="input_ecs_cpu_scale_out_alert"></a> [ecs\_cpu\_scale\_out\_alert](#input\_ecs\_cpu\_scale\_out\_alert) | ECS 서비스의 CPU 사용률 기반 확장 경보 설정 | <pre>map(object({<br/>    alarm_name          = string<br/>    comparison_operator = string<br/>    evaluation_periods  = string<br/>    metric_name         = string<br/>    namespace           = string<br/>    period              = string<br/>    statistic           = string<br/>    threshold           = string<br/>    dimensions = object({<br/>      cluster_name = string<br/>      service_name = string<br/>    })<br/>    env = string<br/>  }))</pre> | n/a | yes |
| <a name="input_ecs_service"></a> [ecs\_service](#input\_ecs\_service) | 서비스 키별 설정. cluster\_key는 같은 환경의 ecs\_cluster 키를 지정한다. | <pre>map(object({<br/>    subnets                       = string<br/>    launch_type                   = string # ECS Launch Type ( EC2 or Fargate )<br/>    cluster_key                   = string<br/>    service_name                  = string # ECS 서비스 도메인명<br/>    desired_count                 = number # ECS 서비스 Task 개수<br/>    container_name                = string # ECS Container Name<br/>    container_port                = number # ALB Listen Container Port<br/>    task_definition_key           = string<br/>    env                           = string<br/>    health_check_grace_period_sec = number # 헬스 체크 그레이스 기간<br/>    assign_public_ip              = bool   # 퍼블릭 IP 지정 여부<br/>    target_group_key              = string<br/>    security_group_key            = string<br/>    deployment_circuit_breaker    = bool<br/>  }))</pre> | n/a | yes |
| <a name="input_ecs_task_definitions"></a> [ecs\_task\_definitions](#input\_ecs\_task\_definitions) | ECS Task Definition 설정 | <pre>map(object({<br/>    network_mode            = string<br/>    launch_type             = string<br/>    task_total_cpu          = string<br/>    task_total_memory       = string<br/>    operating_system_family = string<br/>    cpu_architecture        = string<br/>    task_family             = string<br/>    env                     = string<br/><br/>    volume = object({<br/>      name = string<br/>    })<br/><br/>    ephemeral_storage = number<br/><br/>    containers = list(object({<br/>      name      = string<br/>      image     = string<br/>      version   = string<br/>      cpu       = number<br/>      memory    = number<br/>      port      = number<br/>      protocol  = string<br/>      essential = bool<br/><br/>      environment = list(object({<br/>        name  = string<br/>        value = string<br/>      }))<br/><br/>      mount_points = list(object({<br/>        sourceVolume  = string<br/>        containerPath = string<br/>        readOnly      = bool<br/>      }))<br/><br/>      health_check = object({<br/>        command  = string<br/>        interval = number<br/>        timeout  = number<br/>        retries  = number<br/>      })<br/>      env = string<br/>    }))<br/>  }))</pre> | n/a | yes |
| <a name="input_ecs_task_exec_role_arn"></a> [ecs\_task\_exec\_role\_arn](#input\_ecs\_task\_exec\_role\_arn) | 이미지 가져오기와 로그 전송에 사용할 태스크 실행 역할 ARN | `string` | n/a | yes |
| <a name="input_ecs_task_role_arn"></a> [ecs\_task\_role\_arn](#input\_ecs\_task\_role\_arn) | 컨테이너가 AWS API를 호출할 때 사용하는 태스크 역할 ARN | `string` | n/a | yes |
| <a name="input_private_subnet_ids"></a> [private\_subnet\_ids](#input\_private\_subnet\_ids) | 프라이빗 서브넷 대역 ID([subnet-xxxxxxxx, subnet-xxxxxxxx]) | `list(string)` | n/a | yes |
| <a name="input_public_subnet_ids"></a> [public\_subnet\_ids](#input\_public\_subnet\_ids) | 퍼블릭 서브넷 대역 ID([subnet-xxxxxxxx, subnet-xxxxxxxx]) | `list(string)` | n/a | yes |
| <a name="input_security_group_ids"></a> [security\_group\_ids](#input\_security\_group\_ids) | 보안 그룹 모듈에서 전달한 그룹 키별 ID | `map(string)` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | 공통 태그 설정 | `map(string)` | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_ecs_cluster_arn"></a> [ecs\_cluster\_arn](#output\_ecs\_cluster\_arn) | ECS Cluster ARN 반환 |
| <a name="output_ecs_cluster_id"></a> [ecs\_cluster\_id](#output\_ecs\_cluster\_id) | ECS Cluster ID 반환 |
| <a name="output_ecs_cluster_name"></a> [ecs\_cluster\_name](#output\_ecs\_cluster\_name) | ECS Cluster Name 반환 |
| <a name="output_ecs_service_id"></a> [ecs\_service\_id](#output\_ecs\_service\_id) | ECS Service ID 반환 |
| <a name="output_ecs_service_name"></a> [ecs\_service\_name](#output\_ecs\_service\_name) | ECS Service Name 반환 |
<!-- END_TF_DOCS -->