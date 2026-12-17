# 운영 접근과 네트워크 연동
output "cluster_name" {
  description = "kubeconfig를 생성할 때 사용하는 EKS 클러스터 이름"
  value       = aws_eks_cluster.this.name
}

output "cluster_endpoint" {
  description = "VPC 내부에서 연결하는 Kubernetes API 주소"
  value       = aws_eks_cluster.this.endpoint
}

output "cluster_security_group_id" {
  description = "클러스터와 관리형 노드 그룹에 연결되는 기본 보안 그룹 ID"
  value       = aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
}

output "admin_security_group_id" {
  description = "관리용 호스트에 연결할 Kubernetes API 전용 보안 그룹 ID"
  value       = aws_security_group.admin.id
}

output "node_group_names" {
  description = "노드 그룹 키별 실제 EKS 노드 그룹 이름"
  value       = { for key, group in aws_eks_node_group.workers : key => group.node_group_name }
}
