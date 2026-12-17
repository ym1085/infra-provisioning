---
name: harness
description: infra-provisioning의 Terraform 변경 전후에 공통 지침, 스택 경계, Atlantis와 네트워크 대역을 로컬에서 비교 검증하고 수동 검토 항목을 구분한다.
---

# 인프라 변경 하네스

[공통 지침](../../../AGENTS.md)과 [Terraform 스킬](../terraform/SKILL.md)을 읽고 요청 범위를 확인한다. 검토 요청만 받았다면 검사와 결과 보고에서 멈춘다.

## 실행

저장소 루트에서 Python 3.10 이상과 [검사 의존성](../../../scripts/harness/requirements.txt)을 사용한다. 문서 테스트에는 Git과 terraform-docs도 필요하다.

```bash
uv run --no-project --with-requirements scripts/harness/requirements.txt python -B scripts/harness/check.py
uv run --no-project --with-requirements scripts/harness/requirements.txt python -B -m unittest discover -s tests/harness -v
```

- 설계 단계에서 대상 스택과 소비자, 변경할 자원과 유지할 자원을 구분하고 검사기를 실행해 기존 위반을 파악한다.
- 구현 후 같은 입력으로 검사하고 변경된 루트마다 Terraform 스킬의 검증을 수행한다. 자동 검사는 AWS, GitHub, 실제 state에 연결하지 않는다.
- 기본 검사는 현재 파일을 읽고 `--staged`는 커밋할 파일만 임시 디렉터리에서 검사한다.
- 스킬 연결, 리소스 위치, S3 backend, Atlantis 등록과 버전, 공유 파일 원본과 로컬 모듈의 감시 경로를 대조한다. 현재 규칙은 모듈마다 명시한 `**/*.tf` 패턴을 확인한다. 중첩 모듈과 IAM 정책 의미는 직접 검토한다.
- 종료 코드 1은 위반, 2는 입력 또는 검사 오류다. 실패한 검사를 우회하거나 미실행 항목을 통과로 처리하지 않는다.

## State 검증

- Atlantis 루트마다 S3 backend가 하나 있어야 한다. 기본 workspace만 허용한다. bucket과 key로 소유 스택을 찾고 중복을 차단한다. key는 루트에서 환경부터 스택까지의 경로와 일치해야 한다. 환경이 다르거나 소유자를 찾지 못하면 실패한다.
- 자기 참조와 두 스택 이상의 순환을 검사한다. 각 스택 내부의 리소스와 모듈은 별도로 `terraform validate`와 plan에서 확인한다.
- 기존 `commerce/stg`에 한해 `var.env`와 `var.project_name`은 경로에서 추론하고 표준 버킷 식은 소비자와 같은 버킷으로 가정한다. 네 소비자에서 [공통 입력 검증](../../../env/stg/apnortheast2/commerce/_common/state_inputs.tf)으로 기존 환경, 프로젝트와 버킷을 제한한다. 실제 plan에서 최종 주소와 IAM을 확인한다. 신규 스택의 동적 주소는 미검증으로 차단한다.

## 네트워크 검증

`farm-market`의 network와 compute/eks에서 읽는 `_common/cidrs.json`은 기본 검사에 포함한다. 연결망이나 다른 후보와 대조할 때 검사 명령 끝에 `--networks <로컬 JSON 경로>`를 붙인다. 아래 값은 형식 설명을 위한 테스트 입력이며 실제 할당값이 아니다.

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
- 저장소의 `cidrs.json`에는 가용 영역 접미사를 `zones`에 순서대로 선언하고 각 영역의 `public`과 `private` 서브넷을 쌍으로 지정한다. EKS는 영역 두 개 이상과 RFC 1918 안에 포함되는 /12부터 /24까지의 Service CIDR을 사용한다.
- 환경별 `eks`에 사용 여부를 명시한다. `true`이면 `service`가 필수다. ECS나 EC2만 쓰는 환경은 `false`로 두고 `service`를 생략한다. VPC가 필요 없는 S3 단독 변경에는 네트워크 입력이 필요 없다.
- 중복 JSON 키와 잘못된 IPv4 CIDR을 거부한다. 제공한 목록에서 VPC와 Service CIDR의 중첩, 기존 대역과 충돌, 서브넷의 포함 여부와 상호 중첩을 확인한다. `--networks`를 생략하면 외부 할당과의 중첩은 미검증이다. 실제 Terraform 입력과 대조하고 누락된 계정, 별도 Pod 대역, AZ별 용량은 직접 검토한다.
- 검토 결과에는 자동 검사, 미검증 사항, 권한 및 교체 위험, 후속 결정을 구분한다. 검사 통과는 배포 승인이나 독립 리뷰를 대신하지 않는다.
