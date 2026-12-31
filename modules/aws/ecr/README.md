# ECR 이미지 저장소

`ecr_repository`의 각 항목에 대해 이미지 저장소를 만들고 태그 변경 허용 여부와 푸시 시 검사 여부를 설정한다.

- 저장소 이름은 `<project_name>-<ecr_repository_name>-<env>`로 조합한다. 빌드와 배포 설정에서도 이 이름을 사용한다. `compute/ecs`에는 `repository_urls` 출력을 전달한다.
- `ecr_force_delete`가 참이면 이미지가 남아 있어도 저장소를 삭제할 수 있다. 키를 제거하거나 변경하기 전에 배포와 롤백에 필요한 이미지를 보존한다.
- 적용한 뒤에는 저장소의 이름과 맵 키를 바로 바꾸지 않는다. 이름이 다른 새 키로 저장소를 추가하고 이미지를 복사해 앱을 배포한 뒤 옛 키를 지운다. 이미지가 남은 저장소는 `ecr_force_delete`를 참으로 먼저 적용해야 지울 수 있다.

<!-- BEGIN_TF_DOCS -->
## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_ecr_repository.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecr_repository) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_ecr_repository"></a> [ecr\_repository](#input\_ecr\_repository) | 컨테이너 이미지를 저장할 ECR 리포지토리 설정 | <pre>map(object({<br/>    ecr_repository_name      = string<br/>    ecr_image_tag_mutability = string<br/>    ecr_scan_on_push         = bool<br/>    ecr_force_delete         = bool<br/>  }))</pre> | n/a | yes |
| <a name="input_env"></a> [env](#input\_env) | 자원 이름에 사용할 환경명 | `string` | n/a | yes |
| <a name="input_project_name"></a> [project\_name](#input\_project\_name) | 자원 이름에 사용할 프로젝트명 | `string` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | 공통 태그 설정 | `map(string)` | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_repository_urls"></a> [repository\_urls](#output\_repository\_urls) | 저장소 키별 이미지 주소. compute/ecs가 repository\_key로 조회한다. |
<!-- END_TF_DOCS -->