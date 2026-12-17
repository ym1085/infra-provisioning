output "cluster_name" {
  description = "개발 환경의 kubeconfig를 생성할 때 사용하는 클러스터 이름"
  value       = module.eks.cluster_name
}

output "cluster_endpoint" {
  description = "관리자와 GitOps 연동에 사용하는 프라이빗 Kubernetes API 주소"
  value       = module.eks.cluster_endpoint
}

output "admin_security_group_id" {
  description = "개발 VPC 내부의 관리 호스트에 연결할 보안 그룹 ID"
  value       = module.eks.admin_security_group_id
}
