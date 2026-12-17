# VPC와 서브넷

한 번의 모듈 호출로 VPC 하나와 인터넷 게이트웨이, 퍼블릭 및 프라이빗 라우팅 테이블을 만든다. VPC를 추가할 때는 호출 스택의 네트워크 맵에 키를 추가한다.

- `subnets`의 키마다 퍼블릭과 프라이빗 서브넷을 하나씩 만든다. 가용 영역과 `name_suffix`는 VPC 안에서 중복될 수 없다. 서브넷과 라우팅 테이블 연결은 같은 키를 사용한다.
- `nat_gateway_zone`에 지정한 영역의 퍼블릭 서브넷에 NAT 게이트웨이를 배치한다. 모든 프라이빗 서브넷이 NAT를 공유하므로 영역 간 전송 비용과 단일 영역 장애에 유의한다. 생략하면 NAT와 프라이빗 인터넷 기본 경로를 만들지 않는다.
- `public_subnet_tags`와 `private_subnet_tags`는 공통 태그보다 우선한다. 이름은 프로젝트, 환경, `name_suffix`로 만든다.
- 신규 소비자는 `public_subnet_ids_by_zone`, `private_subnet_ids_by_zone`을 사용한다. 기존 목록 출력은 영역 키 순으로 정렬하므로 항목을 추가할 때 위치가 달라질 수 있다.

<!-- BEGIN_TF_DOCS -->
## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_eip.nat](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eip) | resource |
| [aws_internet_gateway.igw](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/internet_gateway) | resource |
| [aws_nat_gateway.shared](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/nat_gateway) | resource |
| [aws_route.private_default](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route) | resource |
| [aws_route_table.private_route_table](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table) | resource |
| [aws_route_table.public_route_table](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table) | resource |
| [aws_route_table_association.private_route_table_association](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table_association) | resource |
| [aws_route_table_association.public_route_table_association](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table_association) | resource |
| [aws_subnet.private_subnet](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/subnet) | resource |
| [aws_subnet.public_subnet](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/subnet) | resource |
| [aws_vpc.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_enable_dns_hostnames"></a> [enable\_dns\_hostnames](#input\_enable\_dns\_hostnames) | VPC의 DNS 호스트 이름 활성화 여부 | `bool` | n/a | yes |
| <a name="input_enable_dns_support"></a> [enable\_dns\_support](#input\_enable\_dns\_support) | VPC의 Amazon DNS 조회 활성화 여부 | `bool` | n/a | yes |
| <a name="input_env"></a> [env](#input\_env) | 자원 이름에 사용할 환경명 | `string` | n/a | yes |
| <a name="input_project_name"></a> [project\_name](#input\_project\_name) | 자원 이름에 사용할 프로젝트명 | `string` | n/a | yes |
| <a name="input_subnets"></a> [subnets](#input\_subnets) | 가용 영역 키별 영역명, 퍼블릭 및 프라이빗 CIDR, 기존 이름을 유지할 태그 접미사 | <pre>map(object({<br/>    availability_zone = string<br/>    public_cidr       = string<br/>    private_cidr      = string<br/>    name_suffix       = string<br/>  }))</pre> | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | 공통 태그 | `map(string)` | n/a | yes |
| <a name="input_vpc_cidr"></a> [vpc\_cidr](#input\_vpc\_cidr) | VPC의 IPv4 CIDR | `string` | n/a | yes |
| <a name="input_nat_gateway_zone"></a> [nat\_gateway\_zone](#input\_nat\_gateway\_zone) | 공유 NAT 게이트웨이를 배치할 서브넷 맵 키. 생략하면 NAT와 프라이빗 기본 경로를 만들지 않는다. | `string` | `null` | no |
| <a name="input_private_subnet_tags"></a> [private\_subnet\_tags](#input\_private\_subnet\_tags) | 프라이빗 서브넷 전용 태그 | `map(string)` | `{}` | no |
| <a name="input_public_subnet_tags"></a> [public\_subnet\_tags](#input\_public\_subnet\_tags) | 퍼블릭 서브넷 전용 태그 | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_private_route_table_id"></a> [private\_route\_table\_id](#output\_private\_route\_table\_id) | 프라이빗 라우트 테이블 ID |
| <a name="output_private_subnet_ids"></a> [private\_subnet\_ids](#output\_private\_subnet\_ids) | 가용 영역 키 순으로 정렬한 프라이빗 서브넷 ID 목록 |
| <a name="output_private_subnet_ids_by_zone"></a> [private\_subnet\_ids\_by\_zone](#output\_private\_subnet\_ids\_by\_zone) | 가용 영역 키별 프라이빗 서브넷 ID |
| <a name="output_public_route_table_id"></a> [public\_route\_table\_id](#output\_public\_route\_table\_id) | 퍼블릭 라우트 테이블 ID |
| <a name="output_public_subnet_ids"></a> [public\_subnet\_ids](#output\_public\_subnet\_ids) | 가용 영역 키 순으로 정렬한 퍼블릭 서브넷 ID 목록 |
| <a name="output_public_subnet_ids_by_zone"></a> [public\_subnet\_ids\_by\_zone](#output\_public\_subnet\_ids\_by\_zone) | 가용 영역 키별 퍼블릭 서브넷 ID |
| <a name="output_vpc_cidr_block"></a> [vpc\_cidr\_block](#output\_vpc\_cidr\_block) | VPC CIDR 블록 |
| <a name="output_vpc_id"></a> [vpc\_id](#output\_vpc\_id) | 생성된 VPC ID |
<!-- END_TF_DOCS -->