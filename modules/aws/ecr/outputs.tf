output "repository_urls" {
  description = "저장소 키별 이미지 주소. compute/ecs가 repository_key로 조회한다."
  value = {
    for key, repository in aws_ecr_repository.this : key => repository.repository_url
  }
}
