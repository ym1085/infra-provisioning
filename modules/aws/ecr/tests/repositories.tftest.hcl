mock_provider "aws" {
  override_during = plan
}

variables {
  project_name = "sample"
  env          = "dev"
  tags         = { Team = "platform" }

  ecr_repository = {
    api = {
      ecr_repository_name      = "service-api"
      ecr_image_tag_mutability = "IMMUTABLE"
      ecr_scan_on_push         = true
      ecr_force_delete         = false
    }
  }
}

run "api_repository" {
  command = plan

  assert {
    condition = (
      keys(aws_ecr_repository.this) == ["api"] &&
      aws_ecr_repository.this["api"].name == "sample-service-api-dev" &&
      aws_ecr_repository.this["api"].image_tag_mutability == "IMMUTABLE" &&
      aws_ecr_repository.this["api"].image_scanning_configuration[0].scan_on_push &&
      !aws_ecr_repository.this["api"].force_delete &&
      aws_ecr_repository.this["api"].tags["Name"] == "sample-service-api-dev" &&
      aws_ecr_repository.this["api"].tags["Team"] == "platform"
    )
    error_message = "API 저장소의 이름, 태그, 이미지 검사와 삭제 설정이 입력과 일치해야 합니다."
  }
}

run "add_worker_without_changing_api" {
  command = plan

  variables {
    ecr_repository = merge(var.ecr_repository, {
      worker = {
        ecr_repository_name      = "service-worker"
        ecr_image_tag_mutability = "MUTABLE"
        ecr_scan_on_push         = false
        ecr_force_delete         = true
      }
    })
  }

  assert {
    condition = (
      keys(aws_ecr_repository.this) == ["api", "worker"] &&
      aws_ecr_repository.this["api"].name == "sample-service-api-dev" &&
      !aws_ecr_repository.this["api"].force_delete &&
      aws_ecr_repository.this["worker"].name == "sample-service-worker-dev" &&
      aws_ecr_repository.this["worker"].image_tag_mutability == "MUTABLE" &&
      !aws_ecr_repository.this["worker"].image_scanning_configuration[0].scan_on_push &&
      aws_ecr_repository.this["worker"].force_delete
    )
    error_message = "작업자 저장소를 추가해도 API 저장소의 키, 이름과 삭제 보호 설정을 유지해야 합니다."
  }
}

run "remove_worker_keep_api" {
  command = plan

  assert {
    condition = (
      keys(aws_ecr_repository.this) == ["api"] &&
      aws_ecr_repository.this["api"].name == "sample-service-api-dev" &&
      !aws_ecr_repository.this["api"].force_delete
    )
    error_message = "작업자 저장소를 제외하면 기존 API 저장소만 남아야 합니다."
  }
}
