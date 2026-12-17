# 개발 네트워크

[설정](terraform.tfvars)의 `networks`에 VPC별 키를 추가한다. 각 VPC의 `subnets`는 가용 영역 접미사를 키로 사용한다. `nat_gateway_zone`에는 이 키 중 하나를 지정한다. NAT가 필요 없으면 생략한다.

- `networks["main"].private_subnet_ids_by_zone["a"]`처럼 VPC와 영역 키로 서브넷을 선택한다.
- `primary = true`는 기존 이름과 단건 출력이 필요한 VPC 한 곳에만 둔다. 다른 VPC의 이름에는 네트워크 키가 붙는다. 기본 VPC를 지정하지 않으면 VPC가 한 개일 때만 이전 단건 출력을 제공한다.

## 기존 주소 이전

[moved.tf](moved.tf)는 기존 `module.network`를 `module.network["main"]`으로 옮긴 뒤 하위 주소를 변환한다. S3 state 키는 유지한다.

| 대상 | 기존 인덱스 | 새 키 |
| --- | --- | --- |
| 퍼블릭 및 프라이빗 서브넷, 라우팅 테이블 연결 | `0`, `1` | `a`, `c` |
| 탄력적 IP, NAT 게이트웨이, 프라이빗 기본 경로 | `0` | `shared` |

기존 가용 영역 순서와 NAT 위치가 일치하는지 확인한다. 네트워크 plan에서 삭제나 교체가 보이면 적용을 중단하고 이전 주소를 대조한다. [배포 준비](../README.md#최초-배포-준비)를 마친 뒤 네트워크 변경을 먼저 반영하고 소비 스택의 plan을 다시 확인한다.
