mock_provider "aws" {
  override_during = plan
}

override_data {
  target          = data.terraform_remote_state.network
  override_during = plan

  values = {
    outputs = {
      networks = {
        main = {
          vpc_id = "vpc-00000000000000001"
          private_subnet_ids_by_zone = {
            a = "subnet-00000000000000001"
            c = "subnet-00000000000000002"
          }
        }
        analytics = {
          vpc_id = "vpc-00000000000000002"
          private_subnet_ids_by_zone = {
            a = "subnet-00000000000000003"
            c = "subnet-00000000000000004"
          }
        }
      }
    }
  }
}

variables {
  dev_aws_account_id     = "000000000000"
  dev_eks_admin_role_arn = "arn:aws:iam::000000000000:role/test-operator"
}

run "use_dev_network" {
  command = plan

  assert {
    condition = (
      output.clusters.main.cluster_name == "farm-market-dev" &&
      output.clusters["main"].node_group_names["workers"] == "farm-market-dev-workers"
    )
    error_message = "개발 전용 클러스터 이름이 필요합니다."
  }
}

run "reject_foreign_admin" {
  command = plan

  variables {
    dev_eks_admin_role_arn = "arn:aws:iam::111111111111:role/test-operator"
  }

  expect_failures = [var.dev_eks_admin_role_arn]
}
