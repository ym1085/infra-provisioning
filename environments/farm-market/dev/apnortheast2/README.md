# farm-market 개발 환경

서울 리전의 개발용 스택이다. 다른 환경으로 확장할 때는 별도 네트워크와 backend, 실행 권한을 할당한다.

## 네트워크 후보

각 스택은 자체 provider.tf와 common.auto.tfvars를 둔다. 프로젝트와 환경은 두 스택에서 동일하게 유지한다. 공개 가능한 설정만 [네트워크 변수](network/terraform.tfvars)와 [EKS 변수](compute/eks/terraform.tfvars)에 기록한다. 커밋 훅이 두 파일의 대역을 함께 검사한다.

VPC는 `10.10.0.0/16`, EKS Service CIDR은 `172.24.0.0/16`으로 제안한다. Pod는 VPC의 프라이빗 서브넷 주소를 사용한다.

| 가용 영역 | 퍼블릭 | 프라이빗 |
| --- | --- | --- |
| ap-northeast-2a | 10.10.0.0/24 | 10.10.10.0/24 |
| ap-northeast-2c | 10.10.1.0/24 | 10.10.11.0/24 |

- 로컬에서 확인한 기존 VPC와 비교했다. 최초 plan 전에 계정의 실제 할당, VPN 및 피어링 대역을 [하네스](../../../../.agents/skills/harness/SKILL.md#네트워크-검증)의 `--networks`로 대조한다.
- [네트워크](network/main.tf)는 두 가용 영역에서 NAT 하나를 공유한다. 시간당 요금, 트래픽 요금과 영역 간 전송 비용이 발생할 수 있다. NAT를 배치한 가용 영역에 장애가 나면 두 영역의 외부 통신이 중단될 수 있다.
- 퍼블릭과 프라이빗 서브넷은 가용 영역마다 각각 /24이다. 노드 교체와 Pod 증가, 로드밸런서와 제어 영역 인터페이스에 필요한 여유 주소를 배포 전에 확인한다.

## 최초 배포 준비

1. [PR 검증](../../../../.github/workflows/terraform.yml)은 AWS에 접근하지 않는다. 실제 배포 절차를 구성할 때 개발용 AWS 프로필 `farm-market-dev`와 `TF_VAR_dev_aws_account_id`를 준비한다. provider의 계정 검증은 backend 초기화에 적용되지 않는다.
2. 개발 계정이 [backend](network/backend.tf)의 전용 S3 버킷을 서울 리전에 소유하는지 확인한다. 없다면 먼저 버전 관리, 암호화와 퍼블릭 접근 차단을 켜고 준비한다. 해당 경로의 state와 잠금 파일만 접근하도록 권한을 제한한다. 이름이 이미 사용 중이면 해당 버킷을 참조하는 모든 선언을 함께 바꾼다.
3. 먼저 네트워크 plan에서 서브넷 주소, 비용과 다른 스택에 미치는 영향을 검토한다.
4. 네트워크 적용 후 `vpc_id`와 `private_subnet_ids` 출력을 확인한다. `TF_VAR_dev_eks_admin_role_arn`에 개발 계정의 기존 관리자 IAM 역할 ARN을 지정한다. [EKS](compute/eks/main.tf)에서 [network state](compute/eks/remote_state.tf)의 VPC와 프라이빗 서브넷 ID를 읽는다. 이 권한으로 network state 전체를 읽을 수 있으므로 해당 state에 비밀값을 넣지 않는다.
5. EKS plan에서 관리자 접근 권한과 애드온, 노드 그룹을 검토한다. 네트워크 출력이 바뀌면 EKS plan을 다시 생성한다.

## 클러스터와 서비스

- [EKS 모듈](../../../../modules/aws/compute/eks)은 [표준 지원 버전](https://docs.aws.amazon.com/eks/latest/userguide/kubernetes-versions.html) 중 1.36을 사용하도록 호출한다. 초기 노드는 온디맨드 `t3.medium` 한 대다. 최초 배포 직전에 서울 리전의 지원 버전과 애드온 호환성을 확인한다. 노드 한 대는 장애 시 중단될 수 있다.
- [프라이빗 API](https://docs.aws.amazon.com/eks/latest/userguide/cluster-endpoint.html) 접근은 개발 VPC에 연결한 관리 호스트에 `admin_security_group_id`를 붙이고 지정한 IAM 역할로 수행한다. 관리 호스트에 별도로 EKS 및 STS API를 호출할 경로와 권한이 필요하다.
- Terraform은 클러스터, 노드, CoreDNS, kube-proxy, [Pod Identity Agent와 VPC CNI](https://docs.aws.amazon.com/eks/latest/userguide/add-ons-iam.html)를 관리한다. Argo CD 설치와 API, Traefik 배포는 [kubernetes-gitops](https://github.com/ym1085/kubernetes-gitops)에서 진행한다. 로드밸런서 컨트롤러는 별도 설치 대상이다.
- 새 서비스에는 필요한 ECR, S3와 서비스별 권한을 독립적으로 연결한다. ECS, EC2와 ALB는 필요할 때 같은 환경의 network 출력을 소비한다. 네트워크에서 서비스 state를 읽지 않는다.
