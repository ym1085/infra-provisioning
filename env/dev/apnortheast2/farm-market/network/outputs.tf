output "vpc_id" {
  description = "개발 클러스터와 서비스별 보안 그룹이 속할 VPC ID"
  value       = module.network.vpc_id
}

output "private_subnet_ids" {
  description = "가용 영역 순서로 정렬한 EKS 제어 영역과 노드용 프라이빗 서브넷 ID"
  value       = module.network.private_subnet_ids
}

output "public_subnet_ids" {
  description = "외부 로드밸런서에 사용할 퍼블릭 서브넷 ID"
  value       = module.network.public_subnet_ids
}
