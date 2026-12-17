# 개발 EKS

[클러스터 설정](terraform.tfvars)의 `clusters`에 키를 추가한다. `network_key`는 같은 환경의 [네트워크](../../network/terraform.tfvars)에 정의한 키다. 클러스터 이름과 Service CIDR은 겹치지 않게 지정한다.

- 노드가 이미지와 AWS API에 접근할 수 있도록 연결할 VPC에 `nat_gateway_zone`을 지정한다. NAT를 생략하려면 필요한 VPC 엔드포인트 등 대체 경로를 먼저 준비한다.
- 노드 그룹은 각 클러스터의 `node_groups`에 추가한다. 키가 실제 노드 그룹 이름에도 들어가므로 변경 전에 교체 여부를 확인한다.
- [출력](outputs.tf)은 `clusters[키]`로 읽는다. 네트워크의 `networks` 출력에서 클러스터가 사용할 VPC와 프라이빗 서브넷을 먼저 확인한다.

[배포 준비](../../README.md#최초-배포-준비)
