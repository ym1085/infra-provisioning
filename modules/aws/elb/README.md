# 애플리케이션 로드 밸런서

ALB, 리스너와 대상 그룹을 만들고 요청 경로에 따라 트래픽을 전달한다.

- 같은 VPC의 `vpc_id`와 `public_subnet_ids`를 전달한다. 리스너의 `load_balancer_key`에는 `alb` 맵의 키를, 전달 규칙의 `target_group_key`에는 `target_group` 맵의 키를 넣는다.
- 경로와 우선순위를 변경할 때는 같은 리스너의 기존 규칙과 비교한다. 대상 그룹을 교체할 때는 ECS의 대상 등록과 리스너 설정을 함께 확인한다.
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

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_alb"></a> [alb](#input\_alb) | Application Load Balancer 설정 | <pre>map(object({<br/>    name                             = string<br/>    internal                         = bool<br/>    load_balancer_type               = string<br/>    enable_deletion_protection       = bool<br/>    enable_cross_zone_load_balancing = bool<br/>    idle_timeout                     = number<br/>    security_group_key               = string<br/>    env                              = string<br/>  }))</pre> | n/a | yes |
| <a name="input_alb_listener"></a> [alb\_listener](#input\_alb\_listener) | ALB Listener 설정 | <pre>map(object({<br/>    name              = string<br/>    port              = number<br/>    protocol          = string<br/>    load_balancer_key = string<br/>    default_action = object({<br/>      type             = string           # ALB Listener Rule 지정 -> forward, redirect,fixed-response<br/>      target_group_key = optional(string) # target group forward 하는 경우 사용<br/>      fixed_response = optional(object({  # 고정 값을 응답해야 하는 경우 사용<br/>        content_type = optional(string)<br/>        message_body = optional(string)<br/>        status_code  = optional(string)<br/>      }))<br/>    })<br/>    env = string<br/>  }))</pre> | n/a | yes |
| <a name="input_alb_listener_rule"></a> [alb\_listener\_rule](#input\_alb\_listener\_rule) | ALB 리스너의 요청 조건과 전달 규칙 | <pre>map(object({<br/>    type             = string<br/>    path             = list(string)<br/>    listener_key     = string<br/>    target_group_key = string<br/>    priority         = number<br/>  }))</pre> | n/a | yes |
| <a name="input_public_subnet_ids"></a> [public\_subnet\_ids](#input\_public\_subnet\_ids) | 퍼블릭 서브넷 대역 ID([subnet-xxxxxxxx, subnet-xxxxxxxx]) | `list(string)` | n/a | yes |
| <a name="input_security_group_ids"></a> [security\_group\_ids](#input\_security\_group\_ids) | 보안 그룹 모듈에서 전달한 그룹 키별 ID | `map(string)` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | 공통 태그 설정 | `map(string)` | n/a | yes |
| <a name="input_target_group"></a> [target\_group](#input\_target\_group) | ALB 대상 그룹 설정 | <pre>map(object({<br/>    name        = string<br/>    port        = number<br/>    protocol    = string<br/>    target_type = string<br/>    env         = string<br/>    health_check = object({<br/>      path                = string<br/>      enabled             = bool<br/>      healthy_threshold   = number<br/>      interval            = number<br/>      port                = number<br/>      protocol            = string<br/>      timeout             = number<br/>      unhealthy_threshold = number<br/>    })<br/>  }))</pre> | n/a | yes |
| <a name="input_vpc_id"></a> [vpc\_id](#input\_vpc\_id) | VPC ID(이미 생성되어 있는 VPC ID를 data 통해 받아오거나, 아니면 생성된 VPC ID를 넣는다) | `string` | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_alb_arns"></a> [alb\_arns](#output\_alb\_arns) | 생성된 N개의 ALB의 ARN 반환 |
| <a name="output_alb_dns_names"></a> [alb\_dns\_names](#output\_alb\_dns\_names) | 생성된 N개의 ALB의 DNS 반환 |
| <a name="output_alb_listener_arn"></a> [alb\_listener\_arn](#output\_alb\_listener\_arn) | 생성된 N개의 ALB의 listener ARN 반환 |
| <a name="output_alb_target_group_arn"></a> [alb\_target\_group\_arn](#output\_alb\_target\_group\_arn) | 리스너에 연결한 대상 그룹 키별 ARN |
<!-- END_TF_DOCS -->