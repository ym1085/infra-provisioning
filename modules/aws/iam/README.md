# IAM 역할과 정책

역할을 생성하고 직접 정의한 정책이나 ARN으로 조회한 관리형 정책을 연결한다. EC2용 인스턴스 프로파일도 생성한다.

- `iam_policy_attachment`의 `role_key`와 `policy_key`에는 역할과 정책 맵의 키를 넣는다. 사용자 정의 정책과 관리형 정책의 키가 겹치지 않도록 한다. 같은 역할과 정책은 한 번만 연결한다. 적용한 뒤에는 관리형 정책의 맵 키만 바꾸거나 같은 ARN을 두 키에 넣지 않는다. 역할에서 정책이 떨어져 권한이 끊길 수 있다.
- 역할, 정책, 인스턴스 프로파일의 이름은 `<project_name>-<name>-<env>`로 조합한다. 정책의 `statements`에는 권한을 여러 개 넣을 수 있고, 역할과 권한마다 `Condition`으로 조건을 붙일 수 있다.
- 직접 정의한 정책의 이름이나 설명을 바꾸면 정책을 지우고 새로 만드는 동안 권한이 끊긴다. 이름이 다른 새 정책 키를 추가해 연결한 뒤 옛 키를 지운다.
- `secret_access`에 역할 키와 Secret 키를 연결하면 그 역할이 지정한 비밀값만 읽는다. `secret_arns`에는 JSON 키를 붙이지 않은 원본 ARN을 전달한다.
- 역할의 신뢰 정책이나 연결 정책을 바꾸기 전에 해당 역할을 사용하는 EC2와 ECS의 접근 범위가 어떻게 달라지는지 확인한다.
- ECS가 쓰는 역할의 이름과 맵 키는 바로 바꾸지 않는다. 실행 중인 서비스는 옛 역할을 계속 쓰므로 새 태스크가 시작하지 못한다. 이름이 다른 새 역할 키를 추가하고 태스크 정의의 역할 키를 바꿔 앱을 배포한 뒤, 이전 버전으로 되돌릴 일이 없을 때 옛 키를 지운다.

<!-- BEGIN_TF_DOCS -->
## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_iam_instance_profile.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_instance_profile) | resource |
| [aws_iam_policy.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_policy) | resource |
| [aws_iam_role.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy_attachment.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment) | resource |
| [aws_iam_policy.managed_policy](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_env"></a> [env](#input\_env) | 자원 이름에 사용할 환경명 | `string` | n/a | yes |
| <a name="input_iam_custom_policy"></a> [iam\_custom\_policy](#input\_iam\_custom\_policy) | IAM 사용자 생성 정책. statements에 권한을 여러 개 넣을 수 있다. | <pre>map(object({<br/>    name        = string<br/>    description = optional(string)<br/>    version     = optional(string, "2012-10-17")<br/><br/>    statements = list(object({<br/>      Sid       = string<br/>      Action    = list(string)<br/>      Effect    = string<br/>      Resource  = list(string)<br/>      Condition = optional(map(map(list(string))))<br/>    }))<br/>  }))</pre> | n/a | yes |
| <a name="input_iam_custom_role"></a> [iam\_custom\_role](#input\_iam\_custom\_role) | IAM Role 생성 | <pre>map(object({<br/>    name        = string<br/>    description = optional(string)<br/>    version     = optional(string, "2012-10-17")<br/><br/>    statement = object({<br/>      Sid    = string<br/>      Action = string<br/>      Effect = string<br/><br/>      Principal = object({<br/>        Service = string<br/>      })<br/><br/>      Condition = optional(map(map(list(string))))<br/>    })<br/>  }))</pre> | n/a | yes |
| <a name="input_iam_instance_profile"></a> [iam\_instance\_profile](#input\_iam\_instance\_profile) | EC2에 연결할 IAM 인스턴스 프로파일 | <pre>map(object({<br/>    name     = string<br/>    role_key = string<br/>  }))</pre> | n/a | yes |
| <a name="input_iam_managed_policy"></a> [iam\_managed\_policy](#input\_iam\_managed\_policy) | IAM 관리형 정책 | <pre>map(object({<br/>    arn = string<br/>  }))</pre> | n/a | yes |
| <a name="input_iam_policy_attachment"></a> [iam\_policy\_attachment](#input\_iam\_policy\_attachment) | IAM Policy를 Role에 연결 | <pre>map(object({<br/>    role_key   = string<br/>    policy_key = string<br/>  }))</pre> | n/a | yes |
| <a name="input_project_name"></a> [project\_name](#input\_project\_name) | 자원 이름에 사용할 프로젝트명 | `string` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | 공통 태그 설정 | `map(string)` | n/a | yes |
| <a name="input_secret_access"></a> [secret\_access](#input\_secret\_access) | 역할 키별로 읽기를 허용할 Secret 키 | `map(set(string))` | `{}` | no |
| <a name="input_secret_arns"></a> [secret\_arns](#input\_secret\_arns) | Secret 키별 ARN. JSON 키를 붙이지 않은 원본 ARN을 전달한다. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_iam_instance_profile"></a> [iam\_instance\_profile](#output\_iam\_instance\_profile) | 설정 키별 IAM 인스턴스 프로파일 정보 |
| <a name="output_iam_policy_arns"></a> [iam\_policy\_arns](#output\_iam\_policy\_arns) | 설정 키별 IAM 정책 ARN |
| <a name="output_iam_policy_ids"></a> [iam\_policy\_ids](#output\_iam\_policy\_ids) | 설정 키별 IAM 정책 ID |
| <a name="output_iam_policy_names"></a> [iam\_policy\_names](#output\_iam\_policy\_names) | 설정 키별 IAM 정책 이름 |
| <a name="output_iam_role_arns"></a> [iam\_role\_arns](#output\_iam\_role\_arns) | 설정 키별 IAM 역할 ARN |
| <a name="output_iam_role_ids"></a> [iam\_role\_ids](#output\_iam\_role\_ids) | 설정 키별 IAM 역할 ID |
| <a name="output_iam_role_names"></a> [iam\_role\_names](#output\_iam\_role\_names) | 설정 키별 IAM 역할 이름 |
<!-- END_TF_DOCS -->
