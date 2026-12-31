# ECS 서비스

클러스터와 태스크 정의, 서비스를 구성하고 목표 CPU 사용률에 맞춰 태스크 수를 늘리고 줄인다.

- 이름은 `<project_name>-<용도>-<env>`로 조합한다. 서비스의 `cluster_key`에는 `ecs_cluster`의 맵 키를 지정한다.
- 서비스는 `task_definition_key`로 태스크 정의를 선택한다. 로드 밸런서를 쓰는 서비스는 `target_group_key`와 `container_key`를 함께 지정한다. 컨테이너 포트는 태스크 정의에서 가져온다.
- 같은 환경의 서브넷 ID와 ALB 대상 그룹 ARN 맵을 전달한다. 태스크 정의마다 `task_role_key`와 `execution_role_key`로 역할을 선택한다.
- 컨테이너의 `environment`는 이름과 값의 목록이다. 비밀값은 `secret_keys`에 환경 변수 이름과 `secret_value_arns`의 키를 연결한다.
- 로그 그룹은 `logging` 모듈로 만들고 `log_group_names` 출력을 전달한다. 실행 역할에는 ECR 이미지 가져오기, 로그 전송과 비밀값 읽기 권한이 필요하다.
- 처음 띄울 때는 `ecr`을 먼저 적용해 이미지를 올린 뒤 이 모듈을 적용한다. 이미지가 없으면 태스크가 계속 실패하고, 자동 되돌리기를 켠 서비스는 배포를 멈춘다. 멈춘 서비스는 이미지를 올린 뒤 배포 도구로 새 배포를 시작한다.
- 생성 후에는 서비스의 `desired_count`와 `task_definition` 변경을 무시하므로 `task_definition_key`를 바꿔도 실행 중인 서비스는 그대로다. Terraform은 새 태스크 정의만 등록하고 실행 중인 서비스의 버전은 배포 도구가 바꾼다. 지난 태스크 정의는 되돌릴 수 있도록 지우지 않는다.
- 로드 밸런서에 연결한 컨테이너의 키와 포트, `launch_type`은 바로 바꾸지 않는다. 기존 태스크 정의는 그대로 두고 새 태스크 정의 키와 `service_name`이 다른 새 서비스 키를 추가한다. 포트를 바꿀 때는 `elb`의 대상 그룹 키도 새로 추가한다. 연결을 옮긴 뒤 옛 키를 지운다.
- `service_name`, `cluster_key`, `cluster_name`도 바로 바꾸지 않는다. 새 태스크가 준비되기 전에 옛 서비스가 지워져 요청이 끊기고 앱 버전도 Terraform에 적힌 값으로 돌아간다. 새 서비스 키를 추가하고 새 태스크가 정상인지 확인한 뒤 옛 키를 지운다.
- 적용한 뒤에는 이름을 그대로 두고 맵 키만 바꾸지 않는다. 같은 이름의 자원을 지우고 새로 만들다 실패한다.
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
| [aws_ecs_cluster.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_cluster) | resource |
| [aws_ecs_service.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_service) | resource |
| [aws_ecs_task_definition.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_task_definition) | resource |
| [aws_region.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/region) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_alb_tg_arn"></a> [alb\_tg\_arn](#input\_alb\_tg\_arn) | ECS 서비스에 연결할 ALB 대상 그룹 ARN | `map(string)` | n/a | yes |
| <a name="input_ecs_cluster"></a> [ecs\_cluster](#input\_ecs\_cluster) | 클러스터 키별 용도 이름. 서비스는 이 맵의 키로 연결한다. | <pre>map(object({<br/>    cluster_name = string<br/>  }))</pre> | n/a | yes |
| <a name="input_ecs_service"></a> [ecs\_service](#input\_ecs\_service) | 서비스 키별 설정. autoscaling을 생략하면 태스크 수를 자동으로 조정하지 않는다. | <pre>map(object({<br/>    service_name        = string<br/>    cluster_key         = string<br/>    task_definition_key = string<br/>    desired_count       = number<br/><br/>    subnets            = string<br/>    assign_public_ip   = bool<br/>    security_group_key = string<br/><br/>    # 로드 밸런서에 연결하는 서비스에만 지정한다.<br/>    target_group_key              = optional(string)<br/>    container_key                 = optional(string)<br/>    health_check_grace_period_sec = optional(number)<br/><br/>    deployment_circuit_breaker = bool<br/><br/>    autoscaling = optional(object({<br/>      min_capacity       = number<br/>      max_capacity       = number<br/>      cpu_target_percent = number<br/>    }))<br/>  }))</pre> | n/a | yes |
| <a name="input_ecs_task_definitions"></a> [ecs\_task\_definitions](#input\_ecs\_task\_definitions) | ECS Task Definition 설정. containers의 키를 컨테이너 이름으로 사용한다. | <pre>map(object({<br/>    network_mode            = string<br/>    launch_type             = string<br/>    task_total_cpu          = string<br/>    task_total_memory       = string<br/>    operating_system_family = string<br/>    cpu_architecture        = string<br/>    task_family             = string<br/><br/>    task_role_key      = string<br/>    execution_role_key = string<br/><br/>    volumes = optional(set(string), [])<br/><br/>    # 21GiB부터 지정한다. 생략하면 Fargate 기본값인 20GiB를 쓴다.<br/>    ephemeral_storage = optional(number)<br/><br/>    containers = map(object({<br/>      repository_key = string<br/>      version        = string<br/>      cpu            = number<br/>      memory         = number<br/>      port           = number<br/>      protocol       = string<br/>      essential      = bool<br/><br/>      environment = list(object({<br/>        name  = string<br/>        value = string<br/>      }))<br/><br/>      # 환경 변수 이름별 secret_value_arns 키<br/>      secret_keys   = optional(map(string), {})<br/>      log_group_key = string<br/><br/>      mount_points = list(object({<br/>        sourceVolume  = string<br/>        containerPath = string<br/>        readOnly      = bool<br/>      }))<br/><br/>      health_check = object({<br/>        command  = string<br/>        interval = number<br/>        timeout  = number<br/>        retries  = number<br/>      })<br/>    }))<br/>  }))</pre> | n/a | yes |
| <a name="input_env"></a> [env](#input\_env) | 자원 이름에 사용할 환경명 | `string` | n/a | yes |
| <a name="input_execution_role_arns"></a> [execution\_role\_arns](#input\_execution\_role\_arns) | 역할 키별 실행 역할 ARN. 이미지와 비밀값을 가져오고 로그를 보낼 때 사용한다. | `map(string)` | n/a | yes |
| <a name="input_log_group_names"></a> [log\_group\_names](#input\_log\_group\_names) | 로그 그룹 키별 CloudWatch 로그 그룹 이름 | `map(string)` | n/a | yes |
| <a name="input_private_subnet_ids"></a> [private\_subnet\_ids](#input\_private\_subnet\_ids) | 프라이빗 서브넷 ID 목록 | `list(string)` | n/a | yes |
| <a name="input_project_name"></a> [project\_name](#input\_project\_name) | 자원 이름에 사용할 프로젝트명 | `string` | n/a | yes |
| <a name="input_public_subnet_ids"></a> [public\_subnet\_ids](#input\_public\_subnet\_ids) | 퍼블릭 서브넷 ID 목록 | `list(string)` | n/a | yes |
| <a name="input_repository_urls"></a> [repository\_urls](#input\_repository\_urls) | 저장소 키별 ECR 이미지 주소 | `map(string)` | n/a | yes |
| <a name="input_security_group_ids"></a> [security\_group\_ids](#input\_security\_group\_ids) | 보안 그룹 모듈에서 전달한 그룹 키별 ID | `map(string)` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | 공통 태그 설정 | `map(string)` | n/a | yes |
| <a name="input_task_role_arns"></a> [task\_role\_arns](#input\_task\_role\_arns) | 역할 키별 태스크 역할 ARN. 컨테이너가 AWS API를 호출할 때 사용한다. | `map(string)` | n/a | yes |
| <a name="input_secret_value_arns"></a> [secret\_value\_arns](#input\_secret\_value\_arns) | 비밀값 키별 주입 ARN. JSON 비밀값은 `ARN:JSON키::` 형식으로 한 항목만 가리킨다. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_ecs_cluster_arn"></a> [ecs\_cluster\_arn](#output\_ecs\_cluster\_arn) | ECS Cluster ARN 반환 |
| <a name="output_ecs_cluster_id"></a> [ecs\_cluster\_id](#output\_ecs\_cluster\_id) | ECS Cluster ID 반환 |
| <a name="output_ecs_cluster_name"></a> [ecs\_cluster\_name](#output\_ecs\_cluster\_name) | ECS Cluster Name 반환 |
| <a name="output_ecs_service_id"></a> [ecs\_service\_id](#output\_ecs\_service\_id) | ECS Service ID 반환 |
| <a name="output_ecs_service_name"></a> [ecs\_service\_name](#output\_ecs\_service\_name) | ECS Service Name 반환 |
<!-- END_TF_DOCS -->