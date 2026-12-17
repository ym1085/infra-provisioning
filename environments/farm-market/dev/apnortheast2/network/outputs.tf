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

# 기존 단일 네트워크 소비자와의 호환용 출력
output "vpc_id" {
  description = "기본 네트워크의 VPC ID"
  value       = local.primary_network == null ? null : local.primary_network.vpc_id
}

output "private_subnet_ids" {
  description = "기본 네트워크의 가용 영역 키 순으로 정렬한 프라이빗 서브넷 ID"
  value       = local.primary_network == null ? null : local.primary_network.private_subnet_ids
}

output "public_subnet_ids" {
  description = "기본 네트워크의 가용 영역 키 순으로 정렬한 퍼블릭 서브넷 ID"
  value       = local.primary_network == null ? null : local.primary_network.public_subnet_ids
}
