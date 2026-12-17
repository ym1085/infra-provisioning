# S3 버킷

버킷을 만들고 버전 관리, 기본 암호화와 퍼블릭 액세스 차단 설정을 적용한다.

- 버킷 이름은 `s3_bucket` 항목의 `bucket_name`과 `env`로 조합한다. `Name` 태그에는 모듈의 `env`를 사용하므로 두 환경 값을 일치시킨다.
- 모든 리소스에 `ignore_changes = all`이 적용되어 생성 후 설정 변경은 자동 반영되지 않는다. 맵 키를 제거하기 전에는 기존 객체와 버전의 보존 및 복구 방법을 확인한다.

<!-- BEGIN_TF_DOCS -->
## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_s3_bucket.s3](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket) | resource |
| [aws_s3_bucket_public_access_block.public_access_block](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_public_access_block) | resource |
| [aws_s3_bucket_server_side_encryption_configuration.server_side_encrypt](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_server_side_encryption_configuration) | resource |
| [aws_s3_bucket_versioning.versioning](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_versioning) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_env"></a> [env](#input\_env) | AWS 개발 환경 설정 | `string` | n/a | yes |
| <a name="input_project_name"></a> [project\_name](#input\_project\_name) | 프로젝트 이름 설정 | `string` | n/a | yes |
| <a name="input_s3_bucket"></a> [s3\_bucket](#input\_s3\_bucket) | 생성하고자 하는 S3 버킷 정보 기재 | <pre>map(object({<br/>    bucket_name = string<br/>    bucket_versioning = object({<br/>      versioning_configuration = object({<br/>        status = string<br/>      })<br/>    })<br/>    server_side_encryption = object({<br/>      rule = object({<br/>        apply_server_side_encryption_by_default = object({<br/>          sse_algorithm = string<br/>        })<br/>      })<br/>    })<br/>    public_access_block = object({<br/>      block_public_acls       = bool<br/>      block_public_policy     = bool<br/>      ignore_public_acls      = bool<br/>      restrict_public_buckets = bool<br/>    })<br/>    env = string<br/>  }))</pre> | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | 공통 태그 설정 | `map(string)` | n/a | yes |
| <a name="input_aws_region"></a> [aws\_region](#input\_aws\_region) | 기존 호출과의 호환용 입력. 배포 리전은 AWS provider에서 지정한다. | `string` | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_s3_bucket_names"></a> [s3\_bucket\_names](#output\_s3\_bucket\_names) | 생성된 S3 버킷명 목록 |
<!-- END_TF_DOCS -->
