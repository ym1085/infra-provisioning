locals {
  # primary가 없으면 단일 VPC에서만 기존 단건 출력을 제공한다.
  primary_network = one([
    for key, network in module.network : network
    if var.networks[key].primary || length(var.networks) == 1
  ])
}
