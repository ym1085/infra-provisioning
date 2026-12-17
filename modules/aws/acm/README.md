# ACM 인증서

`mode`가 `create`이면 인증서 발급을 요청하고, `import`이면 외부 인증서를 ACM에 등록한다.

- DNS 검증 시 `acm_certificate`와 `route_zone_ids`에 같은 키를 사용한다. 주 도메인과 추가 도메인은 한 인증서당 같은 Route 53 호스팅 영역에 속해야 한다. 영역이 다르면 인증서 키를 분리한다.
- 검증 레코드의 TTL은 `validation_record_ttl`에 초 단위로 지정한다. 외부 인증서의 개인 키는 Git에 저장하지 않는다.
- 모듈은 발급 완료를 기다리지 않는다. 인증서를 교체할 때는 새 인증서의 발급 상태와 리스너에 연결된 ARN을 함께 확인한다.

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
| [aws_route53_record.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_record) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_acm_certificate"></a> [acm\_certificate](#input\_acm\_certificate) | ACM 인증서 설정 | <pre>map(object({<br/>    mode                      = string<br/>    domain_name               = string<br/>    subject_alternative_names = optional(set(string), [])<br/>    dns_validate              = bool<br/><br/>    certificate_body  = optional(string)<br/>    private_key       = optional(string)<br/>    certificate_chain = optional(string)<br/>    env               = string<br/>  }))</pre> | n/a | yes |
| <a name="input_route_zone_ids"></a> [route\_zone\_ids](#input\_route\_zone\_ids) | Route53 Zone ID 맵 (key -> zone\_id) | `map(string)` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | 공통 태그 설정 | `map(string)` | n/a | yes |
| <a name="input_validation_record_ttl"></a> [validation\_record\_ttl](#input\_validation\_record\_ttl) | DNS 검증 레코드의 캐시 유지 시간(초) | `number` | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_acm_certificate_arns"></a> [acm\_certificate\_arns](#output\_acm\_certificate\_arns) | ACM 인증서 ARN 목록 반환 |
<!-- END_TF_DOCS -->
