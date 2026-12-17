# 클러스터와 노드 그룹은 이름이 아닌 맵 키로 추적한다.
clusters = {
  main = {
    primary            = true
    network_key        = "main"
    name               = "farm-market-dev"
    kubernetes_version = "1.36"
    service_ipv4_cidr  = "172.24.0.0/16"

    node_groups = {
      workers = {
        instance_types = ["t3.medium"]
        capacity_type  = "ON_DEMAND"
        ami_type       = "AL2023_x86_64_STANDARD"
        min_size       = 1
        desired_size   = 1
        max_size       = 2
      }
    }
  }
}
