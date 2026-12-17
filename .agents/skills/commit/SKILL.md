---
name: commit
description: infra-provisioning의 커밋 준비, 스테이징 검토, terraform-docs 갱신, 한국어 커밋 메시지와 PR 작성에 사용한다.
---

# 변경 전달

## 브랜치와 병합 순서

- 작업 브랜치는 최신 `dev`에서 만들고 이름은 소문자와 하이픈으로 작성한다.
- 도구와 설정은 `chore/terraform-ci`, 오류 수정은 `fix/ec2-security-group`, 기능은 `feature/farm-market-network`, 문서는 `docs/terraform-guide` 형식을 따른다.
- 기능 브랜치 접두사는 `feature/`로 통일한다. 기능 커밋의 타입은 `feat`를 사용한다.
- 작업 브랜치에서 `dev`로 PR을 연다. 의존하는 변경은 선행 PR 병합 후 최신 `dev`를 기준으로 검증한다.
- 작업 PR이 모두 병합되면 `dev`에서 원격 기본 브랜치로 PR을 연다. 각 PR의 변경 범위, 충돌, 검사 결과를 확인하고 승인받은 범위에서 병합한다. 공유 브랜치에는 직접 push하지 않는다.

## 커밋 전에

1. `git status --short --branch`, `git diff`, `git diff --cached`로 기존 변경과 요청 범위를 구분한다. 메시지 초안 요청이면 초안만 작성한다.
2. Terraform 변경은 [검증 절차](../terraform/SKILL.md)와 [하네스](../harness/SKILL.md)를 따른다. 대상 루트와 호출자, state 의존 방향, 교체 위험과 미실행 검사를 정리한다.
3. 모듈 README에는 사용 목적, 전제 조건과 변경 영향을 직접 쓴다. 자동 표는 변수와 출력의 한국어 `description`에서 생성한다. [커밋 전 확인](../../../README.md#커밋-전-확인)을 따른다.
4. 커밋 요청이 있다면 논리적으로 한 변경에 필요한 파일만 지정해 스테이징한다. 부분 변경과 기존 인덱스를 보존한다. farm-market 개발 스택의 공개 설정인 common.auto.tfvars와 terraform.tfvars만 허용한다. 로컬 tfvars, 키, state, plan 파일을 포함하지 않는다.
5. 최초에 `pre-commit install`로 두 훅을 설치한다. `pre-commit run`으로 로컬 파일 차단, 포맷, 스테이징한 모듈 문서, 하네스, 코드 품질과 변경된 스택, 모듈과 호출자의 terraform validate 결과를 확인한다. `terraform-docs --output-check .`은 작업 디렉터리를 기준으로 하므로 미스테이징 입력과 차이를 구분한다. 문서가 바뀌면 수동 설명과 자동 표를 비교하고 해당 README만 다시 스테이징한다. 실패한 검사를 우회하지 않는다.
6. `git diff --cached --check`와 `git diff --cached`로 최종 범위를 확인한다. 다른 작업이 섞여 있으면 함께 커밋하지 않는다.

## 하드코딩 검토

- 커밋 전 diff에서 새로 추가하거나 변경한 고정값을 확인한다. 설정이나 참조로 대체할 수 있으면 먼저 수정한다. 불가피한 경우에만 [예외 기준](../terraform/SKILL.md#하드코딩-금지)에 따라 코드 주석과 PR 근거를 확인한다.

## 메시지와 PR

- `type(scope): 한국어 제목` 형식으로 한 가지 결과를 적는다. 여러 영역에 걸치면 scope를 생략한다. type은 feat, fix, refactor, docs, test, ci, chore 중에서 고른다.
- 제목 다음 한 줄을 비운다. 본문에는 변경 이유, 영향과 검증 결과를 한 항목씩 쓴다. 공동 작성자나 자동 생성 서명, 가운뎃점은 넣지 않는다. `commit-msg` 훅은 제목 형식, 빈 줄, 본문 유무와 금지 표기를 확인한다. 이유, 영향, 검증 내용은 직접 검토한다.

```text
fix(network): 환경 간 state 참조 차단

- 개발 스택이 운영 네트워크를 읽지 못하도록 대상 경로 확인
- 같은 환경의 정상 참조와 양방향 참조 거부 테스트 통과
```

- 실행 요청 범위에 맞춰 커밋, push, PR을 구분한다. 대상 브랜치는 저장소의 PR 검사 조건과 실제 원격 브랜치를 확인해 정한다.
- PR에는 영향 스택, 선행 의존성, 변경 이유, 테스트와 plan 결과, 교체 및 복구 방법을 적는다. 검토하지 않은 plan의 결과를 추정하지 않는다.
