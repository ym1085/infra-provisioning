# 애플리케이션 로드 밸런서

ALB, 보안 그룹, 리스너와 대상 그룹을 만들고 요청 경로에 따라 트래픽을 전달한다.

- 같은 VPC의 `vpc_id`와 `public_subnet_ids`를 전달한다. 리스너의 `load_balancer_arn`에는 `alb` 맵의 키를, 전달 규칙의 `target_group_name`에는 `target_group` 맵의 키를 넣는다.
- 경로와 우선순위를 변경할 때는 같은 리스너의 기존 규칙과 비교한다. 대상 그룹을 교체할 때는 ECS의 대상 등록과 CodeDeploy의 트래픽 전환 설정을 함께 확인한다.
- 새 규칙은 `referenced_security_group_ids = { api = module.api.security_group_id }`처럼 논리 키로 연결한다. 기존 고정 ID 목록인 `referenced_security_group_id`와 함께 쓰지 않는다. 목록에서 맵으로 바꾸면 규칙 주소가 달라지므로 이전 계획을 먼저 확인한다.

<!-- BEGIN_TF_DOCS -->
## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_lb.alb](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb) | resource |
| [aws_lb_listener.alb_listener](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_listener) | resource |
| [aws_lb_listener_rule.alb_listener_rule](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_listener_rule) | resource |
| [aws_lb_target_group.target_group](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_target_group) | resource |
| [aws_security_group.alb_security_group](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group) | resource |
| [aws_vpc_security_group_egress_rule.alb_egress_rule](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_egress_rule) | resource |
| [aws_vpc_security_group_ingress_rule.alb_ingress_rule](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_ingress_rule) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_alb"></a> [alb](#input\_alb) | Application Load Balancer 설정 | <pre>map(object({<br/>    name                             = string<br/>    internal                         = bool<br/>    load_balancer_type               = string<br/>    enable_deletion_protection       = bool<br/>    enable_cross_zone_load_balancing = bool<br/>    idle_timeout                     = number<br/>    security_group_name              = string<br/>    env                              = string<br/>  }))</pre> | n/a | yes |
| <a name="input_alb_listener"></a> [alb\_listener](#input\_alb\_listener) | ALB Listener 설정 | <pre>map(object({<br/>    name              = string<br/>    port              = number<br/>    protocol          = string<br/>    load_balancer_arn = string<br/>    default_action = object({<br/>      type             = string           # ALB Listener Rule 지정 -> forward, redirect,fixed-response<br/>      target_group_arn = optional(string) # target group forward 하는 경우 사용<br/>      fixed_response = optional(object({  # 고정 값을 응답해야 하는 경우 사용<br/>        content_type = optional(string)<br/>        message_body = optional(string)<br/>        status_code  = optional(string)<br/>      }))<br/>    })<br/>    env = string<br/>  }))</pre> | n/a | yes |
| <a name="input_alb_listener_rule"></a> [alb\_listener\_rule](#input\_alb\_listener\_rule) | ALB 리스너의 요청 조건과 전달 규칙 | <pre>map(object({<br/>    type              = string<br/>    path              = list(string)<br/>    alb_listener_name = string<br/>    target_group_name = string<br/>    priority          = number<br/>  }))</pre> | n/a | yes |
| <a name="input_alb_security_group"></a> [alb\_security\_group](#input\_alb\_security\_group) | ALB 보안그룹 이름 | <pre>map(object({<br/>    security_group_name = string<br/>    description         = string<br/>    env                 = string<br/>  }))</pre> | n/a | yes |
| <a name="input_availability_zones"></a> [availability\_zones](#input\_availability\_zones) | 가용 영역 설정 | `list(string)` | n/a | yes |
| <a name="input_env"></a> [env](#input\_env) | AWS 개발 환경 설정 | `string` | n/a | yes |
| <a name="input_project_name"></a> [project\_name](#input\_project\_name) | 프로젝트 이름 설정 | `string` | n/a | yes |
| <a name="input_public_subnet_ids"></a> [public\_subnet\_ids](#input\_public\_subnet\_ids) | 퍼블릭 서브넷 대역 ID([subnet-xxxxxxxx, subnet-xxxxxxxx]) | `list(string)` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | 공통 태그 설정 | `map(string)` | n/a | yes |
| <a name="input_target_group"></a> [target\_group](#input\_target\_group) | ALB 대상 그룹 설정 | <pre>map(object({<br/>    name        = string<br/>    port        = number<br/>    elb_type    = string<br/>    protocol    = string<br/>    target_type = string<br/>    env         = string<br/>    health_check = object({<br/>      path                = string<br/>      enabled             = bool<br/>      healthy_threshold   = number<br/>      interval            = number<br/>      port                = number<br/>      protocol            = string<br/>      timeout             = number<br/>      unhealthy_threshold = number<br/>      internal            = bool<br/>    })<br/>  }))</pre> | n/a | yes |
| <a name="input_vpc_id"></a> [vpc\_id](#input\_vpc\_id) | VPC ID(이미 생성되어 있는 VPC ID를 data 통해 받아오거나, 아니면 생성된 VPC ID를 넣는다) | `string` | n/a | yes |
| <a name="input_alb_sg_rules"></a> [alb\_sg\_rules](#input\_alb\_sg\_rules) | ALB 보안그룹 규칙 | <pre>map(object({<br/>    type                          = string<br/>    description                   = string<br/>    security_group_key            = string<br/>    from_port                     = number<br/>    to_port                       = number<br/>    ip_protocol                   = string<br/>    cidr_ipv4                     = optional(list(string), [])<br/>    referenced_security_group_id  = optional(list(string))<br/>    referenced_security_group_ids = optional(map(string), {})<br/>  }))</pre> | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_alb_arns"></a> [alb\_arns](#output\_alb\_arns) | 생성된 N개의 ALB의 ARN 반환 |
| <a name="output_alb_dns_names"></a> [alb\_dns\_names](#output\_alb\_dns\_names) | 생성된 N개의 ALB의 DNS 반환 |
| <a name="output_alb_listener_arn"></a> [alb\_listener\_arn](#output\_alb\_listener\_arn) | 생성된 N개의 ALB의 listener ARN 반환 |
| <a name="output_alb_security_group_id"></a> [alb\_security\_group\_id](#output\_alb\_security\_group\_id) | ALB 보안그룹 ID |
| <a name="output_alb_target_group_arn"></a> [alb\_target\_group\_arn](#output\_alb\_target\_group\_arn) | 생성된 N개의 TG의 ARN 반환 |
<!-- END_TF_DOCS -->