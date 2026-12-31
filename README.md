# AWS 인프라 관리

서비스별 AWS 인프라를 Terraform으로 관리합니다. [환경별 스택](environments/)에서 리소스를 구성하고 [AWS 모듈](modules/aws/)을 여러 프로젝트에서 재사용합니다.

## 01. 빠른 시작

[지정된 Terraform 버전](.terraform-version), Git과 pre-commit을 사용합니다. AI 안전 훅에는 Python 3.10 이상, 모듈 문서 갱신에는 terraform-docs가 필요합니다.

```bash
# 커밋 훅 설치
pre-commit install

# 스테이징한 파일의 포맷과 로컬 전용 파일 검사
pre-commit run
```

## 02. 프로젝트 구조

```text
infra-provisioning/
├── environments/
│   └── <project>/
│       ├── dev/<region>/       # 개발
│       └── global/             # 리전에 종속되지 않는 리소스
├── modules/aws/                # 재사용 모듈
├── scripts/                    # 운영 보조 도구와 AI 안전 훅
└── .github/workflows/          # PR 검증
```

각 리전 아래에 `network`, `compute/eks` 등 필요한 스택만 둡니다. `.gitkeep`만 있는 경로는 아직 사용하지 않습니다.

스택마다 별도의 S3 state를 사용합니다. 다른 환경의 state를 읽거나 스택끼리 서로 참조할 수 없습니다.

## 03. 변경과 검증

### 커밋 전 확인

변경 파일을 스테이징한 뒤 `pre-commit run`을 실행합니다. 이전에 이 프로젝트의 메시지 훅을 설치했다면 `pre-commit uninstall --hook-type commit-msg`로 제거합니다. 모듈 문서는 `terraform-docs --output-check .`으로 확인하고 갱신한 README만 검토 후 다시 스테이징합니다.

| 단계 | 검사 범위 |
| --- | --- |
| 커밋 훅 | 로컬 전용 파일 차단과 변경 파일의 `terraform fmt -check -diff` |
| [PR](.github/workflows/terraform.yml) | 전체 포맷 검사, 스택과 모듈별 `terraform init -backend=false` 및 `terraform validate`, 모듈별 모의 `terraform test` |

커밋 전에는 변경 스택, 모듈과 직간접 호출자의 검증 결과를 확인합니다. 입력 규칙, 주석, 모듈 문서, state 관계, CIDR 충돌, IAM 권한, 실제 삭제와 교체 위험은 [검토 지침](.agents/skills/harness/SKILL.md)에 따라 확인합니다. CI는 모의 provider를 쓰는 모듈 테스트만 실행하고 실제 계정의 plan은 실행하지 않습니다.

작업 브랜치에서 `dev`로 PR을 열고, 병합 후 `dev`에서 `master`로 PR을 엽니다. 두 브랜치 모두 최신 기준 브랜치를 반영하고 `validate`를 통과해야 합니다.

**배포는 별도 절차로 진행합니다.** PR 병합으로 AWS 리소스가 변경되지 않습니다. 로컬 `apply`와 `destroy`는 금지합니다.

## 04. 작업별 안내

| 작업 | 참고 문서 |
| --- | --- |
| 스택 구성과 변수 관리 | [Terraform 작성 규칙](.agents/skills/terraform/SKILL.md) |
| 네트워크 대역과 state 검토 | [검증 절차](.agents/skills/harness/SKILL.md) |
| 커밋과 브랜치 정리 | [작업 규칙](.agents/skills/commit/SKILL.md) |
| PR 작성 | [본문 템플릿](.github/pull_request_template.md) |
| Kubernetes 배포 | [kubernetes-gitops](https://github.com/ym1085/kubernetes-gitops) |
