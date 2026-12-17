# 개인 저장소의 Atlantis 운영

현재 범위는 `ym1085/infra-provisioning`의 `dev` 브랜치를 대상으로 하는 `stg/commerce`와 [dev/farm-market](../env/dev/apnortheast2/farm-market) 스택이다. [atlantis.yaml](../atlantis.yaml)은 프로젝트와 변경 감지 범위를 관리한다. 서버에서 [server.yaml](../atlantis/server.yaml)과 [repos.yaml](../atlantis/repos.yaml)을 읽어 명령과 실행 권한을 결정한다.

## 서버 전환

1. 개인 저장소 전용 서버에서 기존 설정을 백업한다. 기존 PR의 plan은 재사용하지 않는다. 새 서버 설정과 프로젝트 설정을 함께 전환한다. 서버에 `commerce-stg-owner`와 `farm-market-dev-owner`가 등록되어야 새 프로젝트 설정을 사용할 수 있다.
2. 검토한 두 YAML 파일을 PR 체크아웃과 분리된 `/etc/atlantis/`에 배치한다. 전용 서버에서는 `atlantis server --config=/etc/atlantis/server.yaml`을 사용한다. 공유 서버에서는 기존 저장소의 설정을 덮어쓰지 않는다.
3. 서버에 GitHub 인증 정보, Webhook secret, 환경별 AWS 권한과 각 스택의 필수 변수를 별도로 제공한다. 서버 환경변수 `AUTOPLAN_USER`에 자동 plan 시 Atlantis의 `USER_NAME`으로 전달되는 GitHub 봇 계정을 지정한다. 서버 관리 UI는 관리자만 접근할 수 있게 한다. 서버가 지정된 Terraform CLI를 내려받거나 해당 버전의 실행 파일을 사용할 수 있어야 한다. 로컬 tfvars는 전송되지 않는다.
4. 소유자의 테스트 PR에서 자동 plan, 공통 파일 변경 시 대상 목록, 타인의 plan과 apply 거부를 확인한다. 실패하면 적용을 중단하고 이전 서버 설정과 저장소 설정을 함께 복구한다. 이미 적용된 state의 호환성은 별도로 확인한다.

## 실행 조건

- 공개 저장소라서 포크 PR과 PR에서 정의한 임의 워크플로를 허용하지 않는다. `dev` 대상, 원본 저장소, 작성자 `ym1085`, 기본 workspace와 각 워크플로에 등록된 스택 경로를 확인한다.
- [승인 요건](https://www.runatlantis.io/docs/command-requirements.html) 중 `approved`는 PR 작성자 외의 승인이 필요하다. 개인 dev와 stg는 `mergeable`과 `undiverged`를 검사하고 `ym1085`의 명시적 apply 요청만 허용한다. `undiverged`에는 `checkout-strategy: merge`가 필요하다. 이 설정을 prod에 상속하지 않는다.
- plan은 소유자와 등록한 자동 실행 계정만 허용한다. 계정 지정이 없으면 소유자만 가능하다. 댓글로 Terraform에 추가 옵션을 전달하거나 잠금을 해제할 수 없다. 잠금은 관리자가 진행 중인 작업과 plan을 확인한 후 서버 UI에서 해제한다.
- 전체 일괄 적용과 자동 병합은 끈다. 브랜치 보호에서 Atlantis의 apply 성공을 apply 전 병합 가능 조건으로 요구하면 진행이 막힐 수 있다.
- [서버 측 저장소 설정](https://www.runatlantis.io/docs/server-side-repo-config.html)은 서버에서 독립적으로 관리한다. 저장소의 예시를 수정해도 서버에는 자동 반영되지 않는다.

## 변경 감지와 검증

- `when_modified`는 루트의 Terraform 파일과 lock 파일, 사용하는 모듈, 심볼릭 링크의 실제 원본을 감시한다. `.terraform-version`은 전체 루트, `_common/provider.tf`는 해당 프로젝트, commerce의 `_common/state_inputs.tf`는 원격 state 소비자 4곳에 영향을 준다. farm-market은 `_common/cidrs.json`도 감시한다. 공통 network 모듈은 두 프로젝트에서 사용하므로 각각 plan을 확인한다.
- `.terraform-version`, `terraform_version`과 `required_version`은 같은 버전을 지정한다. 현재 Terraform은 1.17.3이다. 기존 provider 버전은 각 스택의 `.terraform.lock.hcl`로 유지한다.
- 기본 제공 `init -lockfile=readonly` 후 프로젝트 버전의 Terraform으로 루트와 모듈 포맷을 확인한다. `validate`를 통과하면 `plan -lock=true`를 실행한다. 적용 단계는 Atlantis에 저장한 plan을 사용한다.
- [의존성 표](../README.md#구조와-의존성)에서 변경한 출력의 소비자를 확인한다. 생산자 적용 후 해당 소비자마다 다시 plan한다. 예를 들어 네트워크 변경은 `atlantis plan -p commerce-stg-network`로 검토하고, 반영 후 `elb`와 `compute/ec2`, `compute/ecs`의 plan을 다시 확인한다.

## 개발 EKS 최초 배포

네트워크 PR을 먼저 적용하고 병합한 후 EKS PR을 연다. [프로젝트 의존성](https://www.runatlantis.io/docs/repo-level-atlantis-yaml.html)의 `depends_on`은 적용 순서를 제한한다. 최초 plan 시점에 network state가 없으면 EKS plan은 실패한다. 두 스택이 같은 PR에 포함됐다면 네트워크를 먼저 적용하고 `atlantis plan -p farm-market-dev-compute-eks`를 다시 실행해 최신 출력이 반영된 plan을 확인한다.

[개발 환경 준비 사항](../env/dev/apnortheast2/farm-market/README.md#최초-배포-준비)에 따라 프로필, 관리자 역할과 관리 호스트를 준비한다. 실제 계정 정보나 서버의 비밀값을 PR에 남기지 않는다.
