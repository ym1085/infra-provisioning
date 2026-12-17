# farm-market 개발 환경

서울 리전의 개발용 스택이다. 기존 stg의 `commerce` 버킷이나 리소스를 이전하지 않는다. 다른 환경으로 확장할 때는 별도 네트워크와 backend, 실행 권한을 할당한다.

## 네트워크 후보

[공통 CIDR 파일](_common/cidrs.json)을 Terraform과 커밋 훅에서 함께 읽는다. VPC는 `10.72.0.0/16`, EKS Service CIDR은 `172.24.0.0/16`으로 제안한다. Pod는 VPC의 프라이빗 서브넷 주소를 사용한다.

| 가용 영역 | 퍼블릭 | 프라이빗 |
| --- | --- | --- |
| ap-northeast-2a | 10.72.0.0/24 | 10.72.16.0/20 |
| ap-northeast-2c | 10.72.1.0/24 | 10.72.32.0/20 |

- 로컬에서 확인한 기존 VPC와 비교했다. 최초 plan 전에 계정의 실제 할당, VPN 및 피어링 대역을 [하네스](../../../../.agents/skills/harness/SKILL.md#네트워크-검증)의 `--networks`로 대조한다.
- [네트워크](network/main.tf)는 두 가용 영역에서 NAT 하나를 공유한다. 시간당 요금, 트래픽 요금과 영역 간 전송 비용이 발생할 수 있다. 첫 가용 영역에 장애가 나면 두 영역의 외부 통신이 중단될 수 있다.
- 프라이빗 서브넷은 영역마다 /20이다. 노드 교체와 Pod 증가, 로드밸런서와 제어 영역 인터페이스에 필요한 여유 주소를 배포 전에 확인한다.

## 최초 배포 준비

1. [Atlantis](../../../../docs/ATLANTIS.md)의 서버 설정에 `farm-market-dev-owner`를 등록하고 개발용 역할을 사용하는 AWS 프로필 `farm-market-dev`를 준비한다. `TF_VAR_dev_aws_account_id`에 확인한 개발 계정 ID를 설정한다. provider의 계정 검증은 backend 초기화에 적용되지 않는다.
2. 개발 계정이 [backend](network/backend.tf)의 전용 S3 버킷을 서울 리전에 소유하는지 확인한다. 없다면 먼저 버전 관리, 암호화와 퍼블릭 접근 차단을 켜고 준비한다. 해당 경로의 state와 잠금 파일만 접근하도록 권한을 제한한다. 이름이 이미 사용 중이면 해당 버킷을 참조하는 모든 선언을 함께 바꾼다.
3. `dev` 대상 PR에서 `atlantis plan -p farm-market-dev-network`로 네트워크를 검토한다. 승인한 plan은 소유자가 해당 프로젝트를 지정해 적용한다. 네트워크 변경은 기존 서브넷 주소와 다른 프로젝트의 plan도 함께 확인한다.
