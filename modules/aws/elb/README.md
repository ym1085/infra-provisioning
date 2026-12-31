# 애플리케이션 로드 밸런서

ALB, 리스너와 대상 그룹을 만들고 요청 경로에 따라 트래픽을 전달한다.

- 같은 VPC의 `vpc_id`와 `public_subnet_ids`를 전달한다. 리스너의 `load_balancer_key`에는 `alb` 맵의 키를, 전달 규칙의 `target_group_key`에는 `target_group` 맵의 키를 넣는다.
- 이름은 `<project_name>-<name>-<env>`로 조합한다. 로드 밸런서와 대상 그룹의 이름은 32자까지 쓸 수 있다.
- HTTPS 리스너에는 `certificate_key`와 `ssl_policy`를 지정하고 발급이 끝난 인증서의 ARN을 `certificate_arns`로 전달한다. HTTP 요청을 HTTPS로 옮길 때는 기본 동작에 `redirect`를 쓰고 로드 밸런서의 보안 그룹에서 두 포트를 모두 연다.
- 경로와 우선순위를 변경할 때는 같은 리스너의 기존 규칙과 비교한다. 대상 그룹을 교체할 때는 ECS의 대상 등록과 리스너 설정을 함께 확인한다. 두 규칙의 `priority`를 맞바꿀 때는 빈 번호로 먼저 옮겨 적용한 뒤 다시 적용한다.
- `alb_domain`에 도메인과 `route_zone_ids`의 영역 키를 적으면 도메인을 로드 밸런서에 연결하는 DNS 레코드를 만든다.
- 적용한 뒤에는 로드 밸런서의 `name`, `internal`, `load_balancer_type`과 리스너의 `load_balancer_key`를 바로 바꾸지 않는다. 대상 그룹은 로드 밸런서 하나에만 연결되므로 아래 순서로 옮긴다.
  1. 로드 밸런서, 리스너, 대상 그룹의 새 키와 새 대상 그룹을 쓰는 새 ECS 서비스 키를 추가한다.
  2. 새 서비스의 상태 확인이 통과하면 `alb_domain`의 `load_balancer_key`를 새 키로 바꾼다.
  3. 옛 로드 밸런서로 들어오는 요청이 없어지면 `enable_deletion_protection`을 `false`로 적용한 뒤 옛 키를 모두 지운다.
- HTTPS 리스너를 HTTP로 바꿀 때는 다른 포트의 새 리스너 키를 추가한 뒤 옛 키를 지운다.
- 공통 보안 그룹의 `security_group_ids` 출력을 전달하고 각 항목의 `security_group_key`로 연결한다.

<!-- BEGIN_TF_DOCS -->
## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_lb.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb) | resource |
| [aws_lb_listener.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_listener) | resource |
| [aws_lb_listener_rule.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_listener_rule) | resource |
| [aws_lb_target_group.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_target_group) | resource |
| [aws_route53_record.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_record) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_alb"></a> [alb](#input\_alb) | Application Load Balancer 설정 | <pre>map(object({<br/>    name                       = string<br/>    internal                   = bool<br/>    load_balancer_type         = string<br/>    enable_deletion_protection = bool<br/>    idle_timeout               = number<br/>    security_group_key         = string<br/>  }))</pre> | n/a | yes |
| <a name="input_alb_listener"></a> [alb\_listener](#input\_alb\_listener) | ALB Listener 설정. HTTPS는 certificate\_key와 ssl\_policy가 필요하다. | <pre>map(object({<br/>    name              = string<br/>    port              = number<br/>    protocol          = string<br/>    load_balancer_key = string<br/><br/>    certificate_key = optional(string)<br/>    ssl_policy      = optional(string)<br/><br/>    default_action = object({<br/>      type             = string<br/>      target_group_key = optional(string)<br/><br/>      fixed_response = optional(object({<br/>        content_type = string<br/>        message_body = optional(string)<br/>        status_code  = string<br/>      }))<br/><br/>      redirect = optional(object({<br/>        port        = string<br/>        protocol    = string<br/>        status_code = string<br/>      }))<br/>    })<br/>  }))</pre> | n/a | yes |
| <a name="input_alb_listener_rule"></a> [alb\_listener\_rule](#input\_alb\_listener\_rule) | ALB 리스너의 요청 조건과 전달 규칙 | <pre>map(object({<br/>    type             = string<br/>    path             = list(string)<br/>    listener_key     = string<br/>    target_group_key = string<br/>    priority         = number<br/>  }))</pre> | n/a | yes |
| <a name="input_env"></a> [env](#input\_env) | 자원 이름에 사용할 환경명 | `string` | n/a | yes |
| <a name="input_project_name"></a> [project\_name](#input\_project\_name) | 자원 이름에 사용할 프로젝트명 | `string` | n/a | yes |
| <a name="input_public_subnet_ids"></a> [public\_subnet\_ids](#input\_public\_subnet\_ids) | 퍼블릭 서브넷 대역 ID([subnet-xxxxxxxx, subnet-xxxxxxxx]) | `list(string)` | n/a | yes |
| <a name="input_security_group_ids"></a> [security\_group\_ids](#input\_security\_group\_ids) | 보안 그룹 모듈에서 전달한 그룹 키별 ID | `map(string)` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | 공통 태그 설정 | `map(string)` | n/a | yes |
| <a name="input_target_group"></a> [target\_group](#input\_target\_group) | ALB 대상 그룹 설정 | <pre>map(object({<br/>    name        = string<br/>    port        = number<br/>    protocol    = string<br/>    target_type = string<br/><br/>    health_check = object({<br/>      path                = string<br/>      enabled             = bool<br/>      healthy_threshold   = number<br/>      interval            = number<br/>      port                = number<br/>      protocol            = string<br/>      timeout             = number<br/>      unhealthy_threshold = number<br/>    })<br/>  }))</pre> | n/a | yes |
| <a name="input_vpc_id"></a> [vpc\_id](#input\_vpc\_id) | 대상 그룹을 연결할 VPC ID | `string` | n/a | yes |
| <a name="input_alb_domain"></a> [alb\_domain](#input\_alb\_domain) | 도메인 키별 주소와 연결할 로드 밸런서. Route 53에서 관리하는 도메인만 지정한다. | <pre>map(object({<br/>    domain_name       = string<br/>    zone_key          = string<br/>    load_balancer_key = string<br/>  }))</pre> | `{}` | no |
| <a name="input_certificate_arns"></a> [certificate\_arns](#input\_certificate\_arns) | 인증서 키별 ARN. 리스너의 certificate\_key로 조회한다. | `map(string)` | `{}` | no |
| <a name="input_route_zone_ids"></a> [route\_zone\_ids](#input\_route\_zone\_ids) | 영역 키별 Route 53 영역 ID. 도메인의 zone\_key로 조회한다. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_alb_arns"></a> [alb\_arns](#output\_alb\_arns) | 로드 밸런서 키별 ARN |
| <a name="output_alb_dns_names"></a> [alb\_dns\_names](#output\_alb\_dns\_names) | 로드 밸런서 키별 DNS 이름 |
| <a name="output_alb_listener_arn"></a> [alb\_listener\_arn](#output\_alb\_listener\_arn) | 리스너 키별 ARN |
| <a name="output_alb_target_group_arn"></a> [alb\_target\_group\_arn](#output\_alb\_target\_group\_arn) | 리스너에 연결한 대상 그룹 키별 ARN |
<!-- END_TF_DOCS -->