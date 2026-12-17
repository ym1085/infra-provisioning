output "vpc_id" {
  description = "생성된 VPC ID"
  value       = aws_vpc.this.id
}

output "vpc_cidr_block" {
  description = "VPC CIDR 블록"
  value       = aws_vpc.this.cidr_block
}

output "public_subnet_ids_by_zone" {
  description = "가용 영역 키별 퍼블릭 서브넷 ID"
  value       = { for zone, subnet in aws_subnet.public_subnet : zone => subnet.id }
}

output "public_subnet_ids" {
  description = "가용 영역 키 순으로 정렬한 퍼블릭 서브넷 ID 목록"
  value       = [for subnet in aws_subnet.public_subnet : subnet.id]
}

output "private_subnet_ids_by_zone" {
  description = "가용 영역 키별 프라이빗 서브넷 ID"
  value       = { for zone, subnet in aws_subnet.private_subnet : zone => subnet.id }
}

output "private_subnet_ids" {
  description = "가용 영역 키 순으로 정렬한 프라이빗 서브넷 ID 목록"
  value       = [for subnet in aws_subnet.private_subnet : subnet.id]
}

output "public_route_table_id" {
  description = "퍼블릭 라우트 테이블 ID"
  value       = aws_route_table.public_route_table[*].id
}

output "private_route_table_id" {
  description = "프라이빗 라우트 테이블 ID"
  value       = aws_route_table.private_route_table[*].id
}
