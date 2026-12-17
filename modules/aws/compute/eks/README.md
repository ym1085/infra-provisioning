# EKS 클러스터

현재 구현 전이다. 정의된 리소스와 입출력이 없어 이 모듈을 호출해도 클러스터가 생성되지 않는다.

- 구현 전에 환경별 VPC 및 서브넷, Kubernetes Service CIDR, 노드와 Pod에 필요한 IP 수를 확인한다.
- 클러스터와 노드, 애드온 중 Terraform과 GitOps가 각각 관리할 대상을 정한다. 교체 계획에는 기존 워크로드 이전과 복구 절차를 포함한다.

<!-- BEGIN_TF_DOCS -->
## Providers

No providers.

## Resources

No resources.

## Inputs

No inputs.

## Outputs

No outputs.
<!-- END_TF_DOCS -->