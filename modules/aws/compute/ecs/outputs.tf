output "ecs_cluster_id" {
  description = "ECS Cluster ID 반환"
  value = {
    for key, cluster in aws_ecs_cluster.this : key => cluster.id
  }
}

output "ecs_cluster_name" {
  description = "ECS Cluster Name 반환"
  value = {
    for key, cluster in aws_ecs_cluster.this : key => cluster.name
  }
}

output "ecs_cluster_arn" {
  description = "ECS Cluster ARN 반환"
  value = {
    for key, cluster in aws_ecs_cluster.this : key => cluster.arn
  }
}

output "ecs_service_id" {
  description = "ECS Service ID 반환"
  value = {
    for key, service in aws_ecs_service.this : key => service.id
  }
}

output "ecs_service_name" {
  description = "ECS Service Name 반환"
  value = {
    for key, service in aws_ecs_service.this : key => service.name
  }
}
