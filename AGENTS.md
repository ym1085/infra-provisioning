# infra-provisioning

- Terraform만 사용하고 Terragrunt는 도입하지 않는다. 각 서비스에 필요한 VPC, EKS, ECS, EC2, ALB, S3 등을 선택한다. Kubernetes 배포는 `kubernetes-gitops`가 맡는다.
- 루트는 `environments/<프로젝트>/<환경>/<리전>/<스택>/`에 둔다. 디렉터리 이동 시 기존 S3 state 주소를 보존한다. `infra-terraform`과 Fluent Bit은 비교용이다.
- 같은 프로젝트, 환경, 리전 내에서 [허용된 방향](scripts/harness/state_policy.py)으로만 state를 읽는다. `dev`, `stg`, `prod` 간 모든 방향의 참조, 자기 참조와 순환 참조를 금지한다. 신규 네트워크는 기존 대역과 분리한다.
- 배포 전인 현재 구조에는 `moved` 블록이나 이전 단건 출력 호환 코드를 넣지 않는다. state 변경은 금지한다.
- **하드코딩 금지**. 설정, 입력, 출력 참조, 데이터 조회나 계산으로 해결할 수 없는 경우에만 고정값을 허용한다. [예외 사유](.agents/skills/terraform/SKILL.md#하드코딩-금지)를 코드와 PR에 남긴다.
- Terraform이 관리하는 리소스에 `ManagedBy` 태그를 지정할 때는 FMS와 동일하게 소문자 `terraform`을 사용한다.
- [tfvars 작성 규칙](.agents/skills/terraform/SKILL.md#tfvars-작성-규칙)에 따라 생성 설정은 기능별 최상위 변수와 역할 키로 작성한다. 한국어 제목 위아래에는 `#` 40개를 두고 섹션 사이만 한 줄 비운다. 조회는 원본 키를 유지한다. [커밋 훅](.pre-commit-config.yaml)과 PR에서 검사한다.
- [반복 단위와 자료형](.agents/skills/terraform/SKILL.md#반복-단위와-자료형)은 수명 주기, 고유 키, 순서의 의미로 결정한다. 자원 수가 늘어날 때 기존 주소를 유지한다.
- `dynamic`은 반복하거나 생략할 수 있는 중첩 블록에만 사용한다. 고정된 단건 블록은 직접 작성한다.
- `modules/` 아래 모든 리소스와 data 선언 바로 위에 [네 줄 주석](.agents/skills/terraform/SKILL.md#주석과-설명)을 붙인다. 위아래 구분선 사이에 한국어 용도와 해당 타입의 공식 `# Docs:` 링크를 적는다. 누락, 형식 오류, 잘못된 링크는 커밋과 CI에서 차단한다.
- 같은 모듈에서 리소스 타입별 선언이 하나면 `this`, 여러 개면 역할명을 쓴다. `for_each` 항목 수는 선언 수와 무관하다.
- [코드 가독성](.agents/skills/terraform/SKILL.md#클린-코드와-클린-아키텍처)을 위해 맵 키, 실제 이름, ID와 ARN을 구별한다. 같은 값은 한 번만 입력받고 파생값은 원본에서 계산한다. 설정 묶음 사이에 빈 줄을 두고 반복은 필요한 두 단계까지만 허용한다.
- 사람이 읽기 쉬운 이름과 짧은 함수로 책임을 나눈다. 자동화는 Python을 우선하고 반복 검증에 필요한 스크립트만 둔다.
- 커밋 전에 `pre-commit run`으로 [코드 품질](.agents/skills/terraform/SKILL.md#주석과-설명)과 변경된 스택, 모듈과 호출자의 `terraform validate`를 통과해야 한다.
- 먼저 변경 범위와 기존 diff를 확인한다. 비밀값과 state 원문을 노출하지 않는다. GitHub Actions는 PR 검증만 실행한다.
- AI는 `terraform apply`, `destroy`, 실제 계정 plan, state 변경, 운영 리소스 변경을 직접 또는 다른 도구로 실행하지 않는다. [실행 전 훅](.agents/skills/harness/SKILL.md#ai-실행-제한)을 끄거나 우회하지 않는다.
- 프로젝트 밖의 문서와 파일은 삭제, 이동, 덮어쓰지 않는다. 심볼릭 링크의 실제 대상도 확인한다. 프로젝트 안에서는 요청 범위의 파일만 정리하고 사용자 변경을 보존한다.
- 한국어로 파일 링크와 행 번호, 검증 결과와 미확인 사항만 간결하게 보고한다. 검토 요청만 받았다면 파일을 수정하지 않는다.
- 파일을 수정하기 전에 현재 브랜치를 확인한다. 새 작업은 최신 `dev`에서 작업 브랜치를 만든 뒤 시작한다.
- 작업 브랜치는 `chore/`, `fix/`, `feature/`, `docs/` 중 하나를 사용한다. `dev`와 기본 브랜치에는 직접 push하지 않는다. 작업이 끝나면 [병합 확인 후](.agents/skills/commit/SKILL.md#작업-브랜치-정리) 원격과 로컬 작업 브랜치를 모두 삭제한다.
- 모든 PR은 [기본 템플릿](.github/pull_request_template.md)의 변경 범위, 검증, 영향 및 복구 순서로 작성한다. 담당자는 `ym1085`로 지정하고 [변경 유형에 맞는 레이블](.agents/skills/commit/SKILL.md#pr-담당자와-레이블)을 붙인다.

## 작업별 지침

- [terraform](.agents/skills/terraform/SKILL.md)에서 설계, 코드 가독성, 주석과 의존 규칙을 확인한다.
- [harness](.agents/skills/harness/SKILL.md)로 변경 전후 규칙을 검증한다.
- [commit](.agents/skills/commit/SKILL.md)에서 문서 생성, 커밋과 PR 절차를 확인한다.
