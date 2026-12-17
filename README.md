# farm-market AWS 인프라

Terraform으로 [서울 리전 개발 환경](environments/farm-market/dev/apnortheast2)을 관리한다. Kubernetes 배포는 [kubernetes-gitops](https://github.com/ym1085/kubernetes-gitops)에서 담당한다.

## 빠른 시작

[Terraform 1.17.3](.terraform-version), Python 3.10 이상, Git, uv, pre-commit, terraform-docs가 필요하다.

```bash
pre-commit install
uv run --no-project --with-requirements scripts/harness/requirements.txt python -B scripts/harness/check.py
```

AWS 인증 없이 검사할 수 있다. 첫 Terraform 검증에서 provider를 내려받고 이후에는 캐시를 사용한다.

## 프로젝트 구조

현재 구현된 스택은 **dev 네트워크와 EKS**다. EKS는 같은 환경의 네트워크 state에서 VPC와 프라이빗 서브넷 ID를 읽는다.

| 스택 | 관리 대상 | 설정 |
| --- | --- | --- |
| [network](environments/farm-market/dev/apnortheast2/network) | VPC, 서브넷, NAT 게이트웨이 | [대역과 가용 영역](environments/farm-market/dev/apnortheast2/network/terraform.tfvars) |
| [compute/eks](environments/farm-market/dev/apnortheast2/compute/eks) | 프라이빗 클러스터, 노드 그룹, 애드온 | [Kubernetes 버전과 서비스 대역](environments/farm-market/dev/apnortheast2/compute/eks/terraform.tfvars) |

| 경로 | 역할 |
| --- | --- |
| [environments/farm-market](environments/farm-market) | 환경과 리전별 스택 구성 |
| [modules/aws](modules/aws) | 스택에서 재사용하는 AWS 모듈 |
| [scripts/harness](scripts/harness) | 코드 품질, state 의존성, 네트워크 대역 검사 |
| [tests/harness](tests/harness) | 검사 규칙의 회귀 테스트 |

`.gitkeep`만 있는 디렉터리는 스택을 추가할 때 사용한다. 각 스택은 별도의 S3 state를 사용하며 다른 환경의 state를 참조할 수 없다.

## 커밋 전 확인

1. 변경할 파일을 스테이징하고 `pre-commit run`을 실행한다.
2. 모듈 README가 갱신되면 변경 내용을 확인하고 다시 스테이징한다.
3. `git diff --cached`로 최종 변경을 확인하고 [커밋 규칙](.agents/skills/commit/SKILL.md)에 따라 작성한다.

| 시점 | 검사 범위 |
| --- | --- |
| 커밋 | 포맷, 주석, 모듈 문서, state 의존성, 변경된 스택과 모듈 및 호출자의 `terraform validate` |
| [PR](.github/workflows/terraform.yml) | 전체 스택과 모듈 검증, 하네스 테스트, 모의 plan |

문서만 바꾸면 Terraform 초기화를 건너뛴다. CLI 버전이 바뀌거나 영향 범위가 불분명하면 전체를 검증한다.

## 변경과 배포

작업 브랜치에서 `dev`로 PR을 열고, 병합 후 `dev`에서 `master`로 PR을 연다. 현재 자동화 범위는 검증까지다. 로컬에서 `apply`와 `destroy`를 실행하지 않는다.

[최초 배포 준비](environments/farm-market/dev/apnortheast2/README.md#최초-배포-준비)와 [외부 네트워크 대역 확인](.agents/skills/harness/SKILL.md#네트워크-검증)을 마친 뒤 네트워크부터 배포한다.
