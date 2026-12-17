# 보안 그룹

VPC마다 모듈을 호출하고 `security_group_ids` 출력을 EC2, ECS, ALB에 전달한다. 그룹 이름은 VPC 안에서 고유해야 한다.

- `rules` 키 하나는 한 방향, 한 대상의 허용 규칙이다. 다른 대상은 별도 키로 추가한다. TCP와 UDP는 시작 포트와 종료 포트를 모두 지정한다.
- 대상은 `cidr_ipv4`, 같은 모듈의 `peer_group_key`, 외부 그룹의 `peer_security_group_id` 중 하나다.
- 기존에 서비스 모듈에서 관리하던 그룹을 옮길 때는 실제 리소스와 state 주소를 대조한다. 기존 그룹 삭제나 재생성이 계획되면 배포를 중단한다.

<!-- BEGIN_TF_DOCS -->
## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_security_group.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group) | resource |
| [aws_vpc_security_group_egress_rule.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_egress_rule) | resource |
| [aws_vpc_security_group_ingress_rule.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_ingress_rule) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_security_groups"></a> [security\_groups](#input\_security\_groups) | 그룹 키별 AWS 이름과 용도 | <pre>map(object({<br/>    name        = string<br/>    description = string<br/>  }))</pre> | n/a | yes |
| <a name="input_vpc_id"></a> [vpc\_id](#input\_vpc\_id) | 보안 그룹을 배치할 VPC ID | `string` | n/a | yes |
| <a name="input_rules"></a> [rules](#input\_rules) | 규칙 키 하나에 IPv4 대역, 그룹 키, 외부 그룹 ID 중 하나를 지정한다. | <pre>map(object({<br/>    security_group_key = string<br/>    direction          = string<br/>    description        = string<br/>    ip_protocol        = string<br/>    from_port          = optional(number)<br/>    to_port            = optional(number)<br/><br/>    cidr_ipv4              = optional(string)<br/>    peer_group_key         = optional(string)<br/>    peer_security_group_id = optional(string)<br/>  }))</pre> | `{}` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | 그룹과 규칙에 적용할 공통 태그 | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_security_group_ids"></a> [security\_group\_ids](#output\_security\_group\_ids) | EC2, ECS, ALB에 전달할 그룹 키별 ID |
<!-- END_TF_DOCS -->
