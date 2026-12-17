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
