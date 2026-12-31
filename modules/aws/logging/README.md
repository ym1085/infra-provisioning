# CloudWatch 로그 그룹

`log_group`의 각 항목에 대해 앱 로그를 보관할 로그 그룹을 만들고 보관 일수를 설정한다.

- 로그 그룹 이름은 `<project_name>-<name>-<env>`로 조합한다. `compute/ecs`에는 `log_group_names` 출력을 전달한다.
- 보관 일수가 지난 로그는 지워진다. 맵 키를 제거하거나 이름을 바꾸면 기존 로그도 함께 지워지므로 필요한 로그를 먼저 내보낸다.
- ECS가 쓰는 로그 그룹의 이름과 맵 키는 바로 바꾸지 않는다. 실행 중인 서비스는 옛 로그 그룹을 계속 쓰므로 새 태스크가 시작하지 못한다. 이름이 다른 새 키를 추가하고 태스크 정의의 `log_group_key`를 바꿔 앱을 배포한 뒤, 이전 버전으로 되돌릴 일이 없을 때 옛 키를 지운다.

<!-- BEGIN_TF_DOCS -->
## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_cloudwatch_log_group.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_log_group) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_env"></a> [env](#input\_env) | 자원 이름에 사용할 환경명 | `string` | n/a | yes |
| <a name="input_log_group"></a> [log\_group](#input\_log\_group) | 로그 그룹 키별 용도 이름과 보관 일수. 보관 일수가 0이면 로그를 지우지 않는다. | <pre>map(object({<br/>    name              = string<br/>    retention_in_days = number<br/>  }))</pre> | n/a | yes |
| <a name="input_project_name"></a> [project\_name](#input\_project\_name) | 자원 이름에 사용할 프로젝트명 | `string` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | 공통 태그 설정 | `map(string)` | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_log_group_names"></a> [log\_group\_names](#output\_log\_group\_names) | 로그 그룹 키별 이름. compute/ecs가 log\_group\_key로 조회한다. |
<!-- END_TF_DOCS -->
