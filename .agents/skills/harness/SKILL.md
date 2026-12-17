---
name: harness
description: infra-provisioning의 Terraform 변경 전후에 공통 지침, 스택 경계, GitHub Actions와 네트워크 대역을 로컬에서 비교 검증하고 수동 검토 항목을 구분한다.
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
- environments 하위 main.tf로 스택을 찾고 provider 버전과 잠금 파일, 스킬 연결, 리소스 위치, S3 backend, 모듈 경로를 확인한다. GitHub Actions는 모든 스택을 검증한다.
- 종료 코드 1은 위반, 2는 입력 또는 검사 오류다. 실패한 검사를 우회하거나 미실행 항목을 통과로 처리하지 않는다.

## 코드 품질과 Terraform 검증

- `pre-commit run terraform-validate`는 Git 인덱스를 임시 경로에 복사해 [코드 품질](../../../scripts/harness/quality.py), [Terraform 검증](../../../scripts/harness/validate.py)을 실행한다. 포맷은 별도 훅에서 검사한다. 문서만 바뀌면 provider 초기화를 건너뛴다. 모듈이 바뀌면 직간접 호출자까지, CLI 버전이 바뀌거나 영향 범위를 특정할 수 없으면 전체를 검증한다. PR은 전체 검사와 모의 plan을 실행한다.
- 초기화는 backend를 끄고 실행한다. 루트의 잠금 파일은 읽기 전용이다. provider 설치나 검증에 실패하면 커밋을 중단한다.
- 주석이 설계 의도를 설명하는지, 이름이 역할을 드러내는지, 모듈의 책임이 적절한지는 리뷰에서 확인한다.

## State 검증

- Terraform 루트마다 S3 backend가 하나 있어야 한다. 기본 workspace만 허용한다. bucket과 key로 소유 스택을 찾고 중복을 차단한다. key는 환경/리전/프로젝트/스택/terraform.tfstate 형식을 유지한다. 환경이 다르거나 소유자를 찾지 못하면 실패한다.
- 자기 참조와 두 스택 이상의 순환을 검사한다. 각 스택 내부의 리소스와 모듈은 별도로 `terraform validate`와 plan에서 확인한다.
- 원격 state의 bucket과 key는 정적 문자열로 명시한다. 동적으로 계산하는 주소는 차단한다.

## 네트워크 검증

`farm-market`의 network와 compute/eks에서 읽는 `terraform.tfvars`은 기본 검사에 포함한다. 연결망이나 다른 후보와 대조할 때 검사 명령 끝에 `--networks <로컬 JSON 경로>`를 붙인다. 아래 값은 형식 설명을 위한 테스트 입력이며 실제 할당값이 아니다.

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
- network/terraform.tfvars에는 가용 영역 접미사를 `zones`에 순서대로 선언하고 각 영역의 `public`과 `private` 서브넷을 쌍으로 지정한다. EKS는 영역 두 개 이상과 RFC 1918 안에 포함되는 /12부터 /24까지의 Service CIDR을 사용한다.
- 환경별 `eks`에 사용 여부를 명시한다. `true`이면 `service`가 필수다. ECS나 EC2만 쓰는 환경은 `false`로 두고 `service`를 생략한다. VPC가 필요 없는 S3 단독 변경에는 네트워크 입력이 필요 없다.
- 중복 JSON 키와 잘못된 IPv4 CIDR을 거부한다. 제공한 목록에서 VPC와 Service CIDR의 중첩, 기존 대역과 충돌, 서브넷의 포함 여부와 상호 중첩을 확인한다. `--networks`를 생략하면 외부 할당과의 중첩은 미검증이다. 실제 Terraform 입력과 대조하고 누락된 계정, 별도 Pod 대역, AZ별 용량은 직접 검토한다.
- 검토 결과에는 자동 검사, 미검증 사항, 권한 및 교체 위험, 후속 결정을 구분한다. 검사 통과는 배포 승인이나 독립 리뷰를 대신하지 않는다.
