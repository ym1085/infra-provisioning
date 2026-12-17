output "clusters" {
  description = "클러스터 키별 이름, API 주소, 보안 그룹 ID와 노드 그룹 키별 이름"
  value = {
    for key, cluster in module.eks : key => {
      cluster_name              = cluster.cluster_name
      cluster_endpoint          = cluster.cluster_endpoint
      cluster_security_group_id = cluster.cluster_security_group_id
      admin_security_group_id   = cluster.admin_security_group_id
      node_group_names          = cluster.node_group_names
    }
  }
}

# 기존 단건 출력과 호환
output "cluster_name" {
  description = "개발 환경의 kubeconfig를 생성할 때 사용하는 클러스터 이름"
  value       = local.primary_cluster == null ? null : local.primary_cluster.cluster_name
}

output "cluster_endpoint" {
  description = "관리자와 GitOps 연동에 사용하는 프라이빗 Kubernetes API 주소"
  value       = local.primary_cluster == null ? null : local.primary_cluster.cluster_endpoint
}

output "admin_security_group_id" {
  description = "개발 VPC 내부의 관리 호스트에 연결할 보안 그룹 ID"
  value       = local.primary_cluster == null ? null : local.primary_cluster.admin_security_group_id
}
