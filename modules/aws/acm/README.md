# ACM 인증서

`mode`가 `create`이면 인증서 발급을 요청하고, `import`이면 외부 인증서를 ACM에 등록한다.

- DNS로 검증하는 인증서에는 `route_zone_ids`의 영역 키를 `zone_key`로 지정한다. 주 도메인과 추가 도메인은 한 인증서당 같은 Route 53 호스팅 영역에 속해야 한다. 영역이 다르면 인증서 키를 분리한다.
- 검증 레코드의 TTL은 `validation_record_ttl`에 초 단위로 지정한다. 외부 인증서의 개인 키는 Git에 저장하지 않는다.
- 이름 태그는 `<project_name>-<인증서 키>-<env>`로 조합한다.
- `mode`가 `create`이면 발급이 끝날 때까지 기다린 뒤 ARN을 출력한다. 75분 안에 발급되지 않으면 적용이 실패하므로 이메일로 검증할 때는 담당자가 그 안에 메일을 승인해야 한다. 인증서를 교체할 때는 리스너에 연결된 ARN을 함께 확인한다.
- 새로 만든 영역은 도메인 등록 기관에 네임서버를 넣은 뒤 인증서를 적용한다. 그 전에는 ACM이 검증 레코드를 찾지 못한다.
- 도메인을 추가하거나 뺄 때는 새 인증서 키를 추가하고 `elb`의 `certificate_key`를 바꾼 뒤 옛 키를 지운다. 같은 도메인의 검증 레코드는 두 인증서가 함께 쓴다.

<!-- BEGIN_TF_DOCS -->
## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_acm_certificate.create_certificate](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/acm_certificate) | resource |
| [aws_acm_certificate.import_certificate](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/acm_certificate) | resource |
| [aws_acm_certificate_validation.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/acm_certificate_validation) | resource |
| [aws_route53_record.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_record) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_acm_certificate"></a> [acm\_certificate](#input\_acm\_certificate) | ACM 인증서 설정 | <pre>map(object({<br/>    mode                      = string<br/>    domain_name               = string<br/>    subject_alternative_names = optional(set(string), [])<br/>    dns_validate              = bool<br/><br/>    # DNS로 검증할 때 레코드를 만들 영역의 route_zone_ids 키<br/>    zone_key = optional(string)<br/><br/>    certificate_body  = optional(string)<br/>    private_key       = optional(string)<br/>    certificate_chain = optional(string)<br/>  }))</pre> | n/a | yes |
| <a name="input_env"></a> [env](#input\_env) | 자원 이름에 사용할 환경명 | `string` | n/a | yes |
| <a name="input_project_name"></a> [project\_name](#input\_project\_name) | 자원 이름에 사용할 프로젝트명 | `string` | n/a | yes |
| <a name="input_route_zone_ids"></a> [route\_zone\_ids](#input\_route\_zone\_ids) | Route53 Zone ID 맵 (key -> zone\_id) | `map(string)` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | 공통 태그 설정 | `map(string)` | n/a | yes |
| <a name="input_validation_record_ttl"></a> [validation\_record\_ttl](#input\_validation\_record\_ttl) | DNS 검증 레코드의 캐시 유지 시간(초) | `number` | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_acm_certificate_arns"></a> [acm\_certificate\_arns](#output\_acm\_certificate\_arns) | 인증서 키별 ARN. 새로 발급하는 인증서는 발급이 끝난 뒤 반환한다. |
<!-- END_TF_DOCS -->
