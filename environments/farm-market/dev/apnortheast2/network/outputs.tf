output "vpc_id" {
  description = "생성된 VPC ID"
  value       = module.network.vpc_id
}

output "public_subnet_ids" {
  description = "가용 영역명 순서의 퍼블릭 서브넷 ID"
  value       = module.network.public_subnet_ids
}

output "private_subnet_ids" {
  description = "가용 영역명 순서의 프라이빗 서브넷 ID"
  value       = module.network.private_subnet_ids
}
