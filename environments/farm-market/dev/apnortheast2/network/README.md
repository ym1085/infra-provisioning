# 개발 네트워크

[설정](terraform.tfvars)의 `networks`에 VPC별 키를 추가한다. 각 VPC의 `subnets`는 가용 영역 접미사를 키로 사용한다. `nat_gateway_zone`에는 이 키 중 하나를 지정한다. NAT가 필요 없으면 생략한다.

- `networks["main"].private_subnet_ids_by_zone["a"]`처럼 VPC와 영역 키로 서브넷을 선택한다.
- 먼저 네트워크의 `networks` 출력을 준비하고 소비 스택에서 같은 키를 지정한다.
