# infra-provisioning

개인 AWS 인프라를 Terraform으로 관리한다. [dev의 farm-market](env/dev/apnortheast2/farm-market)은 네트워크와 프라이빗 EKS를 관리한다. 기존 [stg의 commerce](env/stg/apnortheast2/commerce) 8개 스택과 state를 분리한다. 두 프로젝트의 PR 대상 브랜치는 `dev`다. Kubernetes 배포는 [kubernetes-gitops](https://github.com/ym1085/kubernetes-gitops)가 담당한다.

## 구조와 의존성

루트는 `env/<환경>/<리전>/<프로젝트>/<스택>`에 둔다. 각 스택은 독립된 S3 state와 잠금을 사용한다.

### farm-market dev

[network](env/dev/apnortheast2/farm-market/network)에서 VPC와 서브넷을 만들고 [compute/eks](env/dev/apnortheast2/farm-market/compute/eks)에서 같은 환경의 network state를 읽는다. [최초 배포 순서](env/dev/apnortheast2/farm-market/README.md#최초-배포-준비)에 따라 네트워크 적용 후 EKS를 계획한다.

### commerce stg

공통 provider 설정과 원격 state 입력 검증은 [\_common](env/stg/apnortheast2/commerce/_common)에 있다.

| 스택 | AWS 모듈 | 읽는 state |
| --- | --- | --- |
| `global` | [IAM](modules/aws/iam), [ACM](modules/aws/acm), [Route 53](modules/aws/route53) | 없음 |
| `network` | [VPC와 서브넷](modules/aws/network) | 없음 |
| `ecr` | [ECR](modules/aws/ecr) | 없음 |
| `storage` | [S3](modules/aws/s3) | 없음 |
| `elb` | [ALB](modules/aws/elb) | network |
| `compute/ec2` | [EC2](modules/aws/compute/ec2) | global, network |
| `compute/ecs` | [ECS](modules/aws/compute/ecs) | global, network, elb |
| `cicd` | [CodeDeploy](modules/aws/cicd/codedeploy) | global, elb |

새 서비스에는 필요한 모듈만 연결한다. 다른 환경의 state 참조, 자기 참조와 순환 참조를 금지한다. 신규 VPC, 서브넷과 EKS Service CIDR은 [하네스의 네트워크 검증](.agents/skills/harness/SKILL.md#네트워크-검증)을 거쳐 결정한다.

## 개발 환경

[.terraform-version](.terraform-version)에 지정한 Terraform 1.17.3과 Git, Python 3.10 이상, uv, pre-commit, terraform-docs가 필요하다. tfenv를 사용한다면 루트에서 `tfenv install`을 실행한다. Terraform CLI 버전만 바꿀 때는 provider 잠금을 유지한다.

```bash
pre-commit install
uv run --no-project --with-requirements scripts/harness/requirements.txt python -B scripts/harness/check.py
uv run --no-project --with-requirements scripts/harness/requirements.txt python -B -m unittest discover -s tests/harness -v
```

`pre-commit install`은 `pre-commit`과 `commit-msg` 훅을 함께 설치한다. uv는 처음 실행할 때 의존성을 준비한다. farm-market CIDR은 기본 검사 대상이다. 별도 할당 목록을 제공하면 외부 네트워크와의 충돌도 확인한다.

## 커밋 전 확인

1. 모듈 README에서 `BEGIN_TF_DOCS`와 `END_TF_DOCS` 바깥에 목적, 사용 조건, 변경 영향을 적는다. 자동 표에 들어갈 변수와 출력 설명은 Terraform 코드에 작성한다.
2. 필요한 파일만 스테이징한 뒤 `pre-commit run`을 실행한다. 훅은 로컬 전용 파일의 추가를 막고 변경된 HCL 포맷, 스테이징한 모듈 문서와 인프라 규칙을 검사한다.
3. README가 갱신되면 변경을 검토하고 해당 문서를 다시 스테이징한다. 미스테이징 편집이 있으면 보존한다. `terraform-docs --output-check .`은 작업 디렉터리 전체를 검사하므로 별도 작업이 섞여 있는지 확인한다.
4. `git diff --cached --check`와 `git diff --cached`로 범위를 확인한다. [커밋 규칙](.agents/skills/commit/SKILL.md)에 따라 한국어 제목, 빈 줄, 변경 이유와 영향, 검증 결과를 적는다.

## 배포

[Atlantis 설정과 전환 절차](docs/ATLANTIS.md)를 확인한다. 실제 적용은 PR에서 스택별 plan을 검토한 후 Atlantis로 실행한다. 로컬 `apply`와 `destroy`는 금지한다. commerce 스택의 Makefile은 `init`과 `plan`만 제공하며 실제 AWS 접근 권한과 입력값이 필요하다. `make plan`은 tf-summarize로 요약한 뒤 임시 plan을 정리한다.
