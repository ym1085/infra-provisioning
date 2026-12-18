---
name: harness
description: infra-provisioning의 Terraform 변경 전후에 공통 지침, 스택 경계, GitHub Actions와 네트워크 대역을 로컬에서 비교 검증하고 수동 검토 항목을 구분한다.
---

# 인프라 변경 하네스

[공통 지침](../../../AGENTS.md)과 [Terraform 스킬](../terraform/SKILL.md)을 읽고 요청 범위를 확인한다. 검토 요청만 받았다면 검사와 결과 보고에서 멈춘다.

## 검증 범위

- 설명이나 비교 요청에는 관련 코드와 호출부만 확인한다. 검토 중에는 발견한 문제로 작업 범위를 넓히지 않는다.
- 문서나 빈 디렉터리만 바뀌면 변경 내용과 링크를 확인한다. 스킬 연결이 바뀌면 구성 검사도 실행한다.
- 하네스 코드를 바꾸면 구성 검사와 관련 단위 테스트를 실행한다. 공통 검사 로직을 바꾸면 하네스 테스트 전체를 실행한다.
- Terraform 변경은 해당 스택과 모듈, 직간접 호출자를 검증한다. 네트워크와 state 검토는 관련 변경이 있을 때 수행한다.
- 같은 파일과 입력으로 이미 통과한 검사는 반복하지 않는다. 커밋 전 훅과 PR 전체 검증은 그대로 실행한다.

## 실행

저장소 루트에서 Python 3.10 이상과 [검사 의존성](../../../scripts/harness/requirements.txt)을 사용한다. 문서 테스트에는 Git과 terraform-docs도 필요하다.

```bash
uv run --no-project --with-requirements scripts/harness/requirements.txt python -B scripts/harness/check.py
uv run --no-project --with-requirements scripts/harness/requirements.txt python -B -m unittest discover -s tests/harness -v
```

- 구성 검사는 변경 전후에 같은 입력을 사용한다. 자동 검사는 AWS, GitHub, 실제 state에 연결하지 않는다.
- 기본 검사는 현재 파일을 읽고 `--staged`는 커밋할 파일만 임시 디렉터리에서 검사한다.
- environments 하위 main.tf로 스택을 찾고 provider 버전과 잠금 파일, 스킬 연결, 리소스 위치, S3 backend, 모듈 경로를 확인한다. GitHub Actions는 모든 스택을 검증한다.
- 종료 코드 1은 위반, 2는 입력 또는 검사 오류다. 실패한 검사를 우회하거나 미실행 항목을 통과로 처리하지 않는다.

## AI 실행 제한

- [Codex](../../../.codex/hooks.json)와 [Claude Code](../../../.claude/settings.json)의 프로젝트 `PreToolUse` 훅은 같은 [검사기](../../../scripts/harness/agent_guard.py)를 실행한다. 이 저장소에서 세션을 시작하고 신뢰한 훅이 활성화되어 있는지 확인한다.
- Terraform은 포맷, backend를 끈 초기화와 검증만 수행한다. 테스트는 저장소 검증기의 모의 plan으로 제한한다. 인프라 배포, state 변경, 운영 명령, 외부 문서 삭제와 덮어쓰기는 금지한다. 모호한 경로를 추측하지 않는다.
- 훅은 직접 호출과 알려진 래퍼를 검사하고 거부 시 종료 코드 2를 반환한다. 명령 원문과 비밀값은 출력하지 않는다. 일반 터미널이나 임의 프로그램 내부 동작까지 통제하지 못하므로 AI에 운영 변경 권한과 프로젝트 외부 쓰기 권한을 주지 않는다.

## 코드 품질과 Terraform 검증

- `modules/` 아래 모든 리소스와 data의 [네 줄 주석](../terraform/SKILL.md#주석과-설명)을 검사한다. 위아래 구분선, 한국어 용도, 선언 타입에 맞는 공식 문서 링크가 필수다.

- `pre-commit run terraform-validate`는 Git 인덱스를 임시 경로에 복사해 [코드 품질](../../../scripts/harness/quality.py), [Terraform 검증](../../../scripts/harness/validate.py)을 실행한다. 포맷은 별도 훅에서 검사한다. 문서만 바뀌면 provider 초기화를 건너뛴다. 모듈이 바뀌면 직간접 호출자까지, CLI 버전이 바뀌거나 영향 범위를 특정할 수 없으면 전체를 검증한다. PR은 전체 검사와 모의 plan을 실행한다.
- 같은 모듈의 모든 파일에 걸쳐 타입별 단일 선언은 `this`, 복수 선언은 역할명을 강제한다. HCL for 표현식은 두 단계까지만 허용한다. 하드코딩의 기술적 불가피성과 역할명의 의미는 리뷰에서 확인한다.
- [입력과 이름 규칙](../terraform/SKILL.md#클린-코드와-클린-아키텍처)은 수동으로 검토한다. 맵 키와 실제 이름·ID·ARN이 사용처와 일치하는지, 파생값을 중복 입력받는지 확인한다. 새 속성은 기본값과 다른 값을 넣은 모의 테스트에서 최종 리소스에 전달되는지 확인한다.
- 리소스와 모듈의 수량 기반 `count`, 직접적인 `range` 및 목록 인덱스 반복 키, 리터럴로 빈 블록이나 한 블록만 만드는 `dynamic`을 검사한다. 계산식과 간접 참조의 키 안정성은 모의 plan과 리뷰로 확인한다.
- 초기화는 backend를 끄고 실행한다. 루트의 잠금 파일은 읽기 전용이다. provider 설치나 검증에 실패하면 커밋을 중단한다.
- 주석이 설계 의도를 설명하는지, 이름이 역할을 드러내는지, 모듈의 책임이 적절한지는 리뷰에서 확인한다.

- `pre-commit run terraform-tfvars`는 변경한 입력만 인덱스에서 읽는다. [검사기](../../../scripts/harness/tfvars.py)가 [제목·간격·기능 구분·변수명·자원 키](../terraform/SKILL.md#tfvars-작성-규칙), 중복 키, 가용 영역과 서브넷 목록 길이를 검사한다. 로컬은 파일당 오류 세 건까지 표시하고 PR은 전체를 검사해 모두 표시한다. 역할의 의미와 조회 키의 출처는 리뷰에서 확인한다.
- 기존 주소는 [파일별 키 목록](../../../scripts/harness/tfvars_baseline.json)에 명시한 경로만 유지한다. 새 예외를 추가하지 않는다. 주소를 개편할 때 해당 항목도 삭제한다.

## State 검증

- Terraform 루트마다 S3 backend가 하나 있어야 한다. 기본 workspace만 허용한다. bucket과 key로 소유 스택을 찾고 중복을 차단한다. key는 환경/리전/프로젝트/스택/terraform.tfstate 형식을 유지한다. 환경이 다르거나 소유자를 찾지 못하면 실패한다.
- state 참조는 같은 프로젝트, 환경, 리전의 허용된 방향만 가능하고 등록되지 않은 방향은 차단한다. 신규 관계는 [state 정책](../../../scripts/harness/state_policy.py)과 [테스트](../../../tests/harness/test_state.py)에 함께 등록한다.
- 자기 참조와 두 스택 이상의 순환을 검사한다. 각 스택 내부의 리소스와 모듈은 별도로 `terraform validate`와 plan에서 확인한다.
- 원격 state의 bucket과 key는 정적 문자열로 명시한다. 동적으로 계산하는 주소는 차단한다.

## 네트워크 검증

프로젝트별 network와 compute/eks 스택의 `common.auto.tfvars`와 `terraform.tfvars`를 검사한다. 공통 입력은 경로에서 확인한 프로젝트명, 환경, 리전만 허용한다. 연결망이나 다른 후보와 대조할 때 검사 명령 끝에 `--networks <로컬 JSON 경로>`를 붙인다. 아래 값은 형식 설명을 위한 테스트 입력이며 실제 할당값이 아니다.

```json
{
  "reserved": ["10.201.0.0/16"],
  "environments": {
    "dev": {
      "eks": true,
      "vpc": "10.202.0.0/16",
      "service": "172.27.0.0/16",
      "subnets": {"public-a": "10.202.1.0/24", "private-a": "10.202.16.0/20"}
    }
  }
}
```

- `reserved`에는 기존 할당과 연결망을, `environments`에는 저장소에 아직 정의하지 않은 추가 후보만 담는다. 추가 후보가 없으면 `reserved`만 지정한다. 실제 비교 자료는 로컬에서만 관리하고 외부 프로젝트 파일, tfvars, state를 입력하지 않는다.
- 현재 검사기는 기존 network 스택의 `networks`, `subnets`, `public_cidr`, `private_cidr`, 고유한 `name_suffix`와 선택 항목인 `nat_gateway_zone`을 검사한다. 이 구조를 신규 생성 입력의 서식으로 사용하지 않는다. 입력 구조가 달라지면 검사기와 테스트도 함께 갱신한다.
- `clusters`의 각 `network_key`는 같은 프로젝트, 환경, 리전에서 가용 영역이 두 곳 이상인 VPC를 가리킨다. 여러 클러스터가 같은 VPC를 사용할 수 있으며 Service CIDR은 클러스터마다 다른 사설 대역(/12부터 /24까지)을 사용한다. `node_groups`는 클러스터별로 관리한다. 선택 입력인 `taints`는 키별로 `effect`와 선택 값인 `value`만 받는다.
- 입력과 출력은 같은 키를 사용한다. 미배포 구성에서 주소 이전 선언과 단건 호환 입력을 차단한다.
- 외부 JSON의 환경별 `eks`에 사용 여부를 명시한다. `true`이면 `service`가 필수다. ECS나 EC2만 쓰는 환경은 `false`로 두고 `service`를 생략한다. VPC가 필요 없는 S3 단독 변경에는 네트워크 입력이 필요 없다.
- 중복 JSON 키와 잘못된 IPv4 CIDR을 거부한다. 제공한 목록에서 VPC와 Service CIDR의 중첩, 기존 대역과 충돌, 서브넷의 포함 여부와 상호 중첩을 확인한다. `--networks`를 생략하면 외부 할당과의 중첩은 미검증이다. 실제 Terraform 입력과 대조하고 누락된 계정, 별도 Pod 대역, AZ별 용량은 직접 검토한다.
- 검토 결과에는 자동 검사, 미검증 사항, 권한 및 교체 위험, 후속 결정을 구분한다. 검사 통과는 배포 승인이나 독립 리뷰를 대신하지 않는다.
