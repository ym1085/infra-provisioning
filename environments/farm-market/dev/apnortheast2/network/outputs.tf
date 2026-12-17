output "networks" {
  description = "네트워크 키별 VPC ID 및 가용 영역 키별 퍼블릭, 프라이빗 서브넷 ID"
  value = {
    for key, network in module.network : key => {
      vpc_id                     = network.vpc_id
      public_subnet_ids_by_zone  = network.public_subnet_ids_by_zone
      private_subnet_ids_by_zone = network.private_subnet_ids_by_zone
    }
  }
}
