# AWS 인프라 관리

서비스별 AWS 인프라를 Terraform으로 관리합니다. [환경별 스택](environments/)에서 리소스를 구성하고 [AWS 모듈](modules/aws/)을 여러 프로젝트에서 재사용합니다.

## 01. 빠른 시작

[지정된 Terraform 버전](.terraform-version), Python 3.10 이상, Git, uv, pre-commit, terraform-docs가 필요합니다.

```bash
# 커밋 훅 설치
pre-commit install

# AWS 인증 없이 프로젝트 설정 검사
uv run --no-project --with-requirements scripts/harness/requirements.txt python -B scripts/harness/check.py
```

## 02. 프로젝트 구조

```text
infra-provisioning/
├── environments/
│   └── <project>/
│       ├── dev/<region>/       # 개발
│       ├── stg/<region>/       # 스테이징
│       ├── prod/<region>/      # 운영
│       ├── shared/<region>/    # 프로젝트 내 공용 리소스
│       └── global/             # 리전에 종속되지 않는 리소스
├── modules/aws/                # 재사용 모듈
├── scripts/harness/            # 코드 품질과 스택 의존성 검사
├── tests/harness/              # 검사 규칙 테스트
└── .github/workflows/          # PR 검증
```

각 리전 아래에 `network`, `compute/eks` 등 필요한 스택만 둡니다. `.gitkeep`만 있는 경로는 아직 사용하지 않습니다.

스택마다 별도의 S3 state를 사용합니다. 다른 환경의 state를 읽거나 스택끼리 서로 참조할 수 없습니다.

## 03. 변경과 검증

### 커밋 전 확인

변경 파일을 스테이징한 뒤 `pre-commit run`을 실행합니다. 모듈 문서가 갱신되면 변경 내용을 검토하고 다시 스테이징합니다.

| 단계 | 검사 범위 |
| --- | --- |
| 커밋 | 포맷, 주석, 모듈 문서, state 의존성, 변경된 스택과 모듈 및 호출자의 `terraform validate` |
| [PR](.github/workflows/terraform.yml) | 전체 스택과 모듈 검증, 하네스 테스트, 모의 plan |

작업 브랜치에서 `dev`로 PR을 열고, 병합 후 `dev`에서 `master`로 PR을 엽니다. 두 브랜치 모두 `validate` 통과가 필수입니다.

**배포는 별도 절차로 진행합니다.** PR 병합으로 AWS 리소스가 변경되지 않습니다. 로컬 `apply`와 `destroy`는 금지합니다.

## 04. 작업별 안내

| 작업 | 참고 문서 |
| --- | --- |
| 스택 구성과 변수 관리 | [Terraform 작성 규칙](.agents/skills/terraform/SKILL.md) |
| 네트워크 대역과 state 검토 | [검증 절차](.agents/skills/harness/SKILL.md) |
| 커밋과 브랜치 정리 | [작업 규칙](.agents/skills/commit/SKILL.md) |
| PR 작성 | [본문 템플릿](.github/pull_request_template.md) |
| Kubernetes 배포 | [kubernetes-gitops](https://github.com/ym1085/kubernetes-gitops) |
