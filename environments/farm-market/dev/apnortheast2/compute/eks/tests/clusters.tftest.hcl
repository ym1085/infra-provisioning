mock_provider "aws" {
  override_during = plan
}

override_data {
  target          = data.terraform_remote_state.network
  override_during = plan

  values = {
    outputs = {
      vpc_id             = "vpc-00000000000000001"
      private_subnet_ids = ["subnet-00000000000000001", "subnet-00000000000000002"]
    }
  }
}

variables {
  dev_aws_account_id     = "000000000000"
  dev_eks_admin_role_arn = "arn:aws:iam::000000000000:role/test-operator"

  clusters = {
    shared = {
      cluster_name       = "test-dev"
      kubernetes_version = "1.36"
      service_ipv4_cidr  = "172.25.0.0/16"

      node_groups = {
        general-purpose = {
          instance_types = ["t3.medium"]
          capacity_type  = "ON_DEMAND"
          ami_type       = "AL2023_x86_64_STANDARD"
          min_size       = 1
          desired_size   = 1
          max_size       = 2
        }
      }
    }
  }
}

run "independent_cluster_keys" {
  command = plan

  variables {
    clusters = merge(var.clusters, {
      analytics = merge(var.clusters.shared, {
        cluster_name      = "analytics-dev"
        service_ipv4_cidr = "172.28.0.0/16"
        node_groups = {
          batch = var.clusters.shared.node_groups.general-purpose
        }
      })
    })
  }

  assert {
    condition = (
      length(output.clusters) == 2 &&
      output.clusters.shared.cluster_name == "test-dev" &&
      output.clusters.shared.node_group_names.general-purpose == "test-dev-general-purpose" &&
      output.clusters.analytics.node_group_names.batch == "analytics-dev-batch"
    )
    error_message = "두 번째 클러스터에 별도의 노드 그룹을 지정해도 기존 키는 유지해야 합니다."
  }
}

run "keep_shared_without_analytics" {
  command = plan

  assert {
    condition = (
      keys(output.clusters) == ["shared"] &&
      output.clusters.shared.cluster_name == run.independent_cluster_keys.clusters.shared.cluster_name &&
      output.clusters.shared.node_group_names == run.independent_cluster_keys.clusters.shared.node_group_names
    )
    error_message = "추가 클러스터를 제외해도 기존 클러스터와 노드 그룹의 키와 이름은 유지해야 합니다."
  }
}

run "reject_duplicate_cluster_name" {
  command = plan

  variables {
    clusters = merge(var.clusters, {
      duplicate = merge(var.clusters.shared, {
        cluster_name      = upper(var.clusters.shared.cluster_name)
        service_ipv4_cidr = "172.28.0.0/16"
      })
    })
  }

  expect_failures = [var.clusters]
}
