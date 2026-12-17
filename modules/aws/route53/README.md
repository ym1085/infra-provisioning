# Route 53 퍼블릭 호스팅 영역

`route53_zone_settings`의 `mode`가 `create`이면 영역을 생성한다. `import`이면 기존 퍼블릭 영역을 이름으로 조회만 한다.

- `route53_zone_id`는 입력과 같은 키로 영역 ID를 반환한다. ACM의 DNS 검증을 연결하려면 인증서 맵에도 같은 키를 사용한다.
- `create`에서 `import`로 바꾸면 기존 영역이 삭제 대상으로 잡힐 수 있다. 변경 전에 DNS 위임과 검증 레코드의 이전 계획을 확인한다.

<!-- BEGIN_TF_DOCS -->
## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_route53_zone.create_route53_zone](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_zone) | resource |
| [aws_route53_zone.import_route53_zone](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/route53_zone) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_env"></a> [env](#input\_env) | AWS 개발 환경 설정 | `string` | n/a | yes |
| <a name="input_project_name"></a> [project\_name](#input\_project\_name) | 프로젝트 이름 설정 | `string` | n/a | yes |
| <a name="input_route53_zone_settings"></a> [route53\_zone\_settings](#input\_route53\_zone\_settings) | Route53 Zone 설정 | <pre>map(object({<br/>    mode = string<br/>    name = string<br/>  }))</pre> | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | 공통 태그 설정 | `map(string)` | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_route53_zone_id"></a> [route53\_zone\_id](#output\_route53\_zone\_id) | Route53 Zone ID 맵 |
<!-- END_TF_DOCS -->