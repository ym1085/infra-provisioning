# EKS 클러스터

프라이빗 API와 관리형 노드 그룹을 만든다. Terraform이 VPC CNI, Pod Identity Agent, kube-proxy와 CoreDNS를 관리한다. Argo CD, 로드밸런서 컨트롤러와 서비스 배포는 GitOps에서 별도로 구성한다.

- 같은 VPC에서 가용 영역이 다른 프라이빗 서브넷을 두 개 이상 지정한다. VPC DNS와 노드의 ECR, S3, EC2, EKS Auth 접근 경로를 확인한다. VPC CNI가 사용할 Pod 주소와 노드 교체에 필요한 여유 IP를 확보한다.
- `admin_role_arn`에 지정한 기존 역할에 클러스터 관리자 권한을 부여한다. 관리 호스트에 `admin_security_group_id`를 연결한다. 이 그룹은 클러스터 기본 보안 그룹으로 향하는 TCP 443만 허용한다. 이 기본 그룹은 관리형 노드에도 연결된다. 관리 호스트와 AWS API 접근 경로는 별도로 준비한다.
- Pod Identity를 통해 `kube-system/aws-node`에 CNI 권한을 부여한다. 서비스별 AWS 권한은 별도 역할과 서비스 계정으로 분리한다.
- 클러스터마다 모듈을 한 번 호출한다. `node_groups`의 키별로 인스턴스 유형, 용량, 노드 수와 선택적 `taints`를 지정한다. 노드 역할과 서브넷은 같은 클러스터에서 공유한다.
- CoreDNS가 실행될 수 있도록 활성 노드 그룹의 taint와 CoreDNS의 toleration을 대조한다. 노드 수 상한만 설정해도 자동 확장기가 설치되지는 않는다. 제어 영역, 노드, 스토리지와 네트워크에 비용이 발생한다.
- 표준 지원 종료 전에 클러스터와 관리형 애드온의 호환 버전을 검토하고 업그레이드한다. 이름이나 Service CIDR을 바꾸기 전에 클러스터 교체와 워크로드 이전 계획을 확인한다.

<!-- BEGIN_TF_DOCS -->
## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | >= 6.48.0 |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_eks_access_entry.admin](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_access_entry) | resource |
| [aws_eks_access_policy_association.admin](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_access_policy_association) | resource |
| [aws_eks_addon.bootstrap](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_addon) | resource |
| [aws_eks_addon.coredns](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_addon) | resource |
| [aws_eks_addon.vpc_cni](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_addon) | resource |
| [aws_eks_cluster.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_cluster) | resource |
| [aws_eks_node_group.workers](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_node_group) | resource |
| [aws_iam_role.cluster](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role.node](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role.vpc_cni](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy_attachment.cluster](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment) | resource |
| [aws_iam_role_policy_attachment.node](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment) | resource |
| [aws_iam_role_policy_attachment.vpc_cni](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment) | resource |
| [aws_security_group.admin](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group) | resource |
| [aws_vpc_security_group_egress_rule.admin_to_api](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_egress_rule) | resource |
| [aws_vpc_security_group_ingress_rule.api_from_admin](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_ingress_rule) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_admin_role_arn"></a> [admin\_role\_arn](#input\_admin\_role\_arn) | 클러스터 관리자 권한을 부여할 기존 IAM 역할 ARN | `string` | n/a | yes |
| <a name="input_kubernetes_version"></a> [kubernetes\_version](#input\_kubernetes\_version) | 대상 리전에서 표준 지원 중인 Kubernetes 버전. 주 버전과 부 버전만 지정한다. | `string` | n/a | yes |
| <a name="input_name"></a> [name](#input\_name) | 클러스터와 전용 IAM 역할에 사용할 이름. 계정 내에서 고유해야 한다. | `string` | n/a | yes |
| <a name="input_node_groups"></a> [node\_groups](#input\_node\_groups) | 노드 그룹 키별 인스턴스 우선순위, 용량 유형, AMI, 노드 수 및 선택적 taint 설정 | <pre>map(object({<br/>    instance_types = list(string)<br/>    capacity_type  = string<br/>    ami_type       = string<br/>    min_size       = number<br/>    desired_size   = number<br/>    max_size       = number<br/>    taints = optional(map(object({<br/>      value  = optional(string)<br/>      effect = string<br/>    })), {})<br/>  }))</pre> | n/a | yes |
| <a name="input_private_subnet_ids"></a> [private\_subnet\_ids](#input\_private\_subnet\_ids) | 서로 다른 가용 영역 두 곳 이상에서 클러스터와 노드가 사용할 프라이빗 서브넷 ID | `set(string)` | n/a | yes |
| <a name="input_service_ipv4_cidr"></a> [service\_ipv4\_cidr](#input\_service\_ipv4\_cidr) | VPC와 연결망에 겹치지 않는 Kubernetes Service용 RFC 1918 IPv4 대역. 생성 후 변경하면 클러스터가 교체된다. | `string` | n/a | yes |
| <a name="input_vpc_id"></a> [vpc\_id](#input\_vpc\_id) | 프라이빗 서브넷과 관리자 보안 그룹이 속하는 VPC ID | `string` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | 프로젝트와 환경 등 공통 태그 | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_admin_security_group_id"></a> [admin\_security\_group\_id](#output\_admin\_security\_group\_id) | 관리용 호스트에 연결할 Kubernetes API 전용 보안 그룹 ID |
| <a name="output_cluster_endpoint"></a> [cluster\_endpoint](#output\_cluster\_endpoint) | VPC 내부에서 연결하는 Kubernetes API 주소 |
| <a name="output_cluster_name"></a> [cluster\_name](#output\_cluster\_name) | kubeconfig를 생성할 때 사용하는 EKS 클러스터 이름 |
| <a name="output_cluster_security_group_id"></a> [cluster\_security\_group\_id](#output\_cluster\_security\_group\_id) | 클러스터와 관리형 노드 그룹에 연결되는 기본 보안 그룹 ID |
| <a name="output_node_group_names"></a> [node\_group\_names](#output\_node\_group\_names) | 노드 그룹 키별 실제 EKS 노드 그룹 이름 |
<!-- END_TF_DOCS -->
