# infra-provisioning

- Terraform만 사용하고 Terragrunt는 도입하지 않는다. 신규 프로젝트는 `farm-market`이다. 각 서비스에 필요한 VPC, EKS, ECS, EC2, ALB, S3 등을 선택한다. Kubernetes 배포는 `kubernetes-gitops`가 맡는다.
- 루트는 `env/<환경>/<리전>/<프로젝트>/<스택>/`에 둔다. 기존 `commerce`의 주소와 state를 보존한다. `infra-terraform`과 Fluent Bit은 비교용이다.
- 같은 환경 안에서만 state를 읽는다. `dev`, `stg`, `prod` 간 모든 방향의 참조, 자기 참조와 순환 참조를 금지한다. 신규 네트워크는 기존 대역과 분리한다.
- 사람이 읽기 쉬운 이름과 짧은 함수로 책임을 나눈다. 자동화는 Python을 우선하고 반복 검증에 필요한 스크립트만 둔다.
- 먼저 변경 범위와 기존 diff를 확인한다. 실제 배포는 PR과 Atlantis로 진행한다. 로컬 apply와 destroy는 금지한다. 비밀값과 state 원문을 노출하지 않는다.
- 한국어로 파일 링크와 행 번호, 검증 결과와 미확인 사항만 간결하게 보고한다. 검토 요청만 받았다면 파일을 수정하지 않는다.
- 작업 브랜치는 `chore/`, `fix/`, `feature/`, `docs/` 중 하나를 사용한다. `dev`와 기본 브랜치에는 직접 push하지 않는다.

## 작업별 지침

- [terraform](.agents/skills/terraform/SKILL.md)에서 설계, 코드 가독성, 주석과 의존 규칙을 확인한다.
- [harness](.agents/skills/harness/SKILL.md)로 변경 전후 규칙을 검증한다.
- [commit](.agents/skills/commit/SKILL.md)에서 문서 생성, 커밋과 PR 절차를 확인한다.
