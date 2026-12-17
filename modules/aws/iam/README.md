# IAM 역할과 정책

역할을 생성하고 직접 정의한 정책이나 ARN으로 조회한 관리형 정책을 연결한다. EC2용 인스턴스 프로파일도 생성한다.

- `iam_policy_attachment`의 `role_name`과 `policy_name`에는 역할과 정책 맵의 키를 넣는다. 사용자 정의 정책과 관리형 정책의 키가 겹치지 않도록 한다.
- 역할의 신뢰 정책이나 연결 정책을 바꾸기 전에 해당 역할을 사용하는 EC2, ECS, CodeDeploy의 접근 범위가 어떻게 달라지는지 확인한다.

<!-- BEGIN_TF_DOCS -->
## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_iam_instance_profile.ec2_iam_instance_profile](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_instance_profile) | resource |
| [aws_iam_policy.custom_policy](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_policy) | resource |
| [aws_iam_role.custom_role](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy_attachment.role_policy_attachment](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment) | resource |
| [aws_iam_policy.managed_policy](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_iam_custom_policy"></a> [iam\_custom\_policy](#input\_iam\_custom\_policy) | IAM 사용자 생성 정책 | <pre>map(object({<br/>    name        = optional(string)<br/>    description = optional(string)<br/>    version     = optional(string)<br/>    statement = optional(object({<br/>      Sid      = optional(string)<br/>      Action   = optional(list(string))<br/>      Effect   = optional(string)<br/>      Resource = optional(list(string))<br/>    }))<br/>    env = string<br/>  }))</pre> | n/a | yes |
| <a name="input_iam_custom_role"></a> [iam\_custom\_role](#input\_iam\_custom\_role) | IAM Role 생성 | <pre>map(object({<br/>    name        = optional(string)<br/>    description = optional(string)<br/>    version     = optional(string)<br/>    statement = object({<br/>      Sid    = optional(string)<br/>      Action = string<br/>      Effect = string<br/>      Principal = object({<br/>        Service = string<br/>      })<br/>    })<br/>    env = string<br/>  }))</pre> | n/a | yes |
| <a name="input_iam_instance_profile"></a> [iam\_instance\_profile](#input\_iam\_instance\_profile) | IAM instance profile | <pre>map(object({<br/>    name      = string<br/>    role_name = string<br/>  }))</pre> | n/a | yes |
| <a name="input_iam_managed_policy"></a> [iam\_managed\_policy](#input\_iam\_managed\_policy) | IAM 관리형 정책 | <pre>map(object({<br/>    name = string<br/>    arn  = string<br/>    env  = string<br/>  }))</pre> | n/a | yes |
| <a name="input_iam_policy_attachment"></a> [iam\_policy\_attachment](#input\_iam\_policy\_attachment) | IAM Policy를 Role에 연결 | <pre>map(object({<br/>    role_name   = optional(string)<br/>    policy_name = optional(string)<br/>  }))</pre> | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | 공통 태그 설정 | `map(string)` | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_iam_instance_profile"></a> [iam\_instance\_profile](#output\_iam\_instance\_profile) | Map of IAM instance profiles |
| <a name="output_iam_policy_arns"></a> [iam\_policy\_arns](#output\_iam\_policy\_arns) | Map of IAM policy ARNs |
| <a name="output_iam_policy_ids"></a> [iam\_policy\_ids](#output\_iam\_policy\_ids) | Map of IAM policy IDs |
| <a name="output_iam_policy_names"></a> [iam\_policy\_names](#output\_iam\_policy\_names) | Map of IAM policy names |
| <a name="output_iam_role_arns"></a> [iam\_role\_arns](#output\_iam\_role\_arns) | Map of IAM role ARNs |
| <a name="output_iam_role_ids"></a> [iam\_role\_ids](#output\_iam\_role\_ids) | Map of IAM role IDs |
| <a name="output_iam_role_names"></a> [iam\_role\_names](#output\_iam\_role\_names) | Map of IAM role names |
<!-- END_TF_DOCS -->
