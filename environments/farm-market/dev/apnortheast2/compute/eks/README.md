# 개발 EKS

[클러스터 설정](terraform.tfvars)의 `clusters`에 용도별 키를 추가한다. `shared`는 개발 서비스가 공유하는 클러스터의 주소 키이고 `cluster_name`은 AWS에서 사용할 이름이다. 모든 클러스터가 같은 환경의 VPC를 사용한다. 클러스터 이름과 Service CIDR은 겹치지 않게 지정한다.

- 노드가 이미지와 AWS API에 접근할 수 있도록 연결할 VPC에 `nat_gateway_count = 1`을 지정한다. NAT를 생략하려면 필요한 VPC 엔드포인트 등 대체 경로를 먼저 준비한다.
- 노드 그룹은 각 클러스터의 `node_groups`에 추가한다. 범용 노드 그룹 키는 `general-purpose`다. 키가 실제 노드 그룹 이름에도 들어가므로 변경 전에 교체 여부를 확인한다.
- [출력](outputs.tf)은 `clusters[키]`로 읽는다. 네트워크의 `vpc_id`, `private_subnet_ids` 출력에서 클러스터가 사용할 VPC와 프라이빗 서브넷을 먼저 확인한다.

[배포 준비](../../README.md#최초-배포-준비)
