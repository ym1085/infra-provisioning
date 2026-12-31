# S3 버킷

버킷을 만들고 버전 관리, 기본 암호화와 퍼블릭 액세스 차단 설정을 적용한다.

- 버킷 이름은 `<project_name>-<bucket_name>-<env>`로 조합한다. `Name` 태그도 같은 이름을 사용한다.
- 버전 관리, 암호화, 공개 차단 설정을 바꾸면 기존 버킷에 반영된다. 버전 관리를 끌 때는 `Suspended`를 사용한다. 버킷에는 `prevent_destroy`가 있어 맵 키를 제거하거나 이름을 바꾸면 plan이 실패한다. 삭제 방지를 풀기 전에는 기존 객체와 버전의 보존 및 복구 방법을 확인한다.

<!-- BEGIN_TF_DOCS -->
## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_s3_bucket.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket) | resource |
| [aws_s3_bucket_public_access_block.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_public_access_block) | resource |
| [aws_s3_bucket_server_side_encryption_configuration.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_server_side_encryption_configuration) | resource |
| [aws_s3_bucket_versioning.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_versioning) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_env"></a> [env](#input\_env) | 자원 이름에 사용할 환경명 | `string` | n/a | yes |
| <a name="input_project_name"></a> [project\_name](#input\_project\_name) | 자원 이름에 사용할 프로젝트명 | `string` | n/a | yes |
| <a name="input_s3_bucket"></a> [s3\_bucket](#input\_s3\_bucket) | 버킷 키별 이름, 버전 관리와 암호화 설정 | <pre>map(object({<br/>    bucket_name          = string<br/>    versioning_status    = string<br/>    encryption_algorithm = string<br/><br/>    public_access_block = object({<br/>      block_public_acls       = bool<br/>      block_public_policy     = bool<br/>      ignore_public_acls      = bool<br/>      restrict_public_buckets = bool<br/>    })<br/>  }))</pre> | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | 공통 태그 설정 | `map(string)` | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_s3_bucket_arns"></a> [s3\_bucket\_arns](#output\_s3\_bucket\_arns) | 버킷 키별 ARN. IAM 정책의 대상으로 사용한다. |
| <a name="output_s3_bucket_names"></a> [s3\_bucket\_names](#output\_s3\_bucket\_names) | 생성된 S3 버킷명 목록 |
<!-- END_TF_DOCS -->
