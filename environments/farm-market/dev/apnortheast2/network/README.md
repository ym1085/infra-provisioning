# 개발 네트워크

[설정](terraform.tfvars)에서 VPC 한 개와 가용 영역별 퍼블릭, 프라이빗 서브넷을 구성한다.
세 목록의 같은 위치가 한 영역이다. 순서를 바꿀 때는 세 목록을 함께 옮긴다.
공유 NAT는 첫 영역에 배치하므로 첫 영역을 바꾸면 NAT가 이동한다.
`nat_gateway_count`가 0이면 NAT와 프라이빗 기본 경로가 없다.

[출력](outputs.tf)은 `vpc_id`, `public_subnet_ids`, `private_subnet_ids`다. 서브넷 ID는 가용 영역명 순으로 정렬한다.
