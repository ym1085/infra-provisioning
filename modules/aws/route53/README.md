# Route 53 퍼블릭 호스팅 영역

`route53_zone_settings`의 `mode`가 `create`이면 영역을 생성한다. `import`이면 기존 퍼블릭 영역을 이름으로 조회만 한다.

- `route53_zone_id`는 입력과 같은 키로 영역 ID를 반환한다. `acm` 인증서와 `elb` 도메인의 `zone_key`에 이 키를 적는다.
- 새로 만든 영역은 `route53_name_servers` 출력의 네임서버를 도메인 등록 기관에 넣어야 동작한다. 인증서는 그 뒤에 적용한다.
- `create`에서 `import`로 바꾸면 기존 영역이 삭제 대상으로 잡힐 수 있다. 변경 전에 DNS 위임과 검증 레코드의 이전 계획을 확인한다.

<!-- BEGIN_TF_DOCS -->
## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_route53_zone.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_zone) | resource |
| [aws_route53_zone.import_route53_zone](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/route53_zone) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_route53_zone_settings"></a> [route53\_zone\_settings](#input\_route53\_zone\_settings) | Route53 Zone 설정 | <pre>map(object({<br/>    mode = string<br/>    name = string<br/>  }))</pre> | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | 공통 태그 설정 | `map(string)` | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_route53_name_servers"></a> [route53\_name\_servers](#output\_route53\_name\_servers) | 새로 만든 영역 키별 네임서버. 도메인 등록 기관에 입력한다. |
| <a name="output_route53_zone_id"></a> [route53\_zone\_id](#output\_route53\_zone\_id) | Route53 Zone ID 맵 |
<!-- END_TF_DOCS -->