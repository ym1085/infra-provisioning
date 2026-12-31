mock_provider "aws" {
  override_during = plan
}

variables {
  project_name = "sample"
  env          = "dev"
  tags         = {}

  log_group = {
    app = {
      name              = "app"
      retention_in_days = 30
    }

    worker = {
      name              = "worker"
      retention_in_days = 7
    }
  }
}

run "log_groups_follow_each_item" {
  command = plan

  assert {
    condition = (
      aws_cloudwatch_log_group.this["app"].name == "sample-app-dev" &&
      aws_cloudwatch_log_group.this["worker"].name == "sample-worker-dev"
    )
    error_message = "로그 그룹 이름에 프로젝트와 환경이 들어가야 합니다."
  }

  assert {
    condition = (
      aws_cloudwatch_log_group.this["app"].retention_in_days == 30 &&
      aws_cloudwatch_log_group.this["worker"].retention_in_days == 7
    )
    error_message = "로그 그룹마다 입력한 보관 일수를 사용해야 합니다."
  }

  assert {
    condition = (
      output.log_group_names.app == "sample-app-dev" &&
      output.log_group_names.worker == "sample-worker-dev"
    )
    error_message = "입력한 키로 로그 그룹 이름을 출력해야 합니다."
  }
}
