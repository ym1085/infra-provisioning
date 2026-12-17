# ECS용 CodeDeploy

ECS 블루/그린 배포에 필요한 애플리케이션, 배포 그룹과 트래픽 전환 방식을 구성한다.

- 서비스 역할 ARN, ECS 클러스터와 서비스, 실서비스용 및 테스트용 ALB 리스너와 대상 그룹 두 개를 준비한다. `listener_arns`에는 `alb_listener_arn` 맵의 키를 넣는다.
- 클러스터, 서비스, 대상 그룹 이름에는 모듈이 환경 접미사를 붙인다. 이름이나 리스너를 변경할 때는 두 트래픽 경로와 롤백 대상을 확인한다.

<!-- BEGIN_TF_DOCS -->
## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_codedeploy_app.codedeploy_app](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/codedeploy_app) | resource |
| [aws_codedeploy_deployment_config.codedeploy_deployment_config](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/codedeploy_deployment_config) | resource |
| [aws_codedeploy_deployment_group.codedeploy_deployment_group](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/codedeploy_deployment_group) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_alb_listener_arn"></a> [alb\_listener\_arn](#input\_alb\_listener\_arn) | ALB Listener 이름 -> ARN Map 매핑 | `map(string)` | n/a | yes |
| <a name="input_codedeploy_app"></a> [codedeploy\_app](#input\_codedeploy\_app) | CodeDeploy Application 생성 | <pre>map(object({<br/>    compute_platform = string<br/>    name             = string<br/>    env              = string<br/>  }))</pre> | n/a | yes |
| <a name="input_codedeploy_deployment_config"></a> [codedeploy\_deployment\_config](#input\_codedeploy\_deployment\_config) | CodeDeploy 배포 구성 생성 | <pre>map(object({<br/>    deployment_config_name = string<br/>    compute_platform       = string<br/>    traffic_routing_config = object({<br/>      type = string<br/>      time_based_canary = object({<br/>        interval   = number<br/>        percentage = number<br/>      })<br/>    })<br/>  }))</pre> | n/a | yes |
| <a name="input_codedeploy_deployment_group"></a> [codedeploy\_deployment\_group](#input\_codedeploy\_deployment\_group) | CodeDeploy Deployment Group 생성 | <pre>map(object({<br/>    app_name               = string<br/>    deployment_group_name  = string<br/>    deployment_config_name = string<br/><br/>    auto_rollback_configuration = object({<br/>      enabled = bool<br/>      events  = string<br/>    })<br/><br/>    blue_green_deployment_config = object({<br/>      deployment_ready_option = object({<br/>        action_on_timeout    = string<br/>        wait_time_in_minutes = number<br/>      })<br/>      terminate_blue_instances_on_deployment_success = object({<br/>        action                           = string<br/>        termination_wait_time_in_minutes = number<br/>      })<br/>    })<br/><br/>    deployment_style = object({<br/>      deployment_type   = string<br/>      deployment_option = string<br/>    })<br/><br/>    ecs_service = object({<br/>      cluster_name = string<br/>      service_name = string<br/>    })<br/><br/>    load_balancer_info = object({<br/>      target_group_pair_info = object({<br/>        prod_traffic_route = object({<br/>          listener_arns = string<br/>        })<br/>        test_traffic_route = object({<br/>          listener_arns = string<br/>        })<br/>        target_group = list(object({<br/>          name = string<br/>        }))<br/>      })<br/>    })<br/>    env = string<br/>  }))</pre> | n/a | yes |
| <a name="input_env"></a> [env](#input\_env) | AWS 개발 환경 설정 | `string` | n/a | yes |
| <a name="input_project_name"></a> [project\_name](#input\_project\_name) | 프로젝트 이름 설정 | `string` | n/a | yes |
| <a name="input_service_role_arn"></a> [service\_role\_arn](#input\_service\_role\_arn) | CodeDeploy가 배포에 사용할 서비스 역할 ARN | `string` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | 공통 태그 설정 | `map(string)` | n/a | yes |

## Outputs

No outputs.
<!-- END_TF_DOCS -->