locals {
  networks = data.terraform_remote_state.network.outputs.networks

  # 단건 출력은 기본 클러스터가 명확한 경우에만 유지한다.
  primary_cluster = one([
    for key, cluster in module.eks : cluster
    if var.clusters[key].primary || length(var.clusters) == 1
  ])
}
