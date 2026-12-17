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

  clusters = {
    main = {
      primary            = true
      network_key        = "main"
      name               = "test-dev"
      kubernetes_version = "1.36"
      service_ipv4_cidr  = "172.25.0.0/16"

      node_groups = {
        workers = {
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
      analytics = merge(var.clusters.main, {
        name              = "analytics-dev"
        primary           = false
        network_key       = "analytics"
        service_ipv4_cidr = "172.28.0.0/16"
        node_groups = {
          batch = var.clusters.main.node_groups.workers
        }
      })
    })
  }

  assert {
    condition = (
      length(output.clusters) == 2 &&
      output.cluster_name == "test-dev" &&
      output.clusters.main.node_group_names.workers == "test-dev-workers" &&
      output.clusters.analytics.node_group_names.batch == "analytics-dev-batch"
    )
    error_message = "두 번째 클러스터에 별도의 네트워크와 노드 그룹을 지정해도 기존 키는 유지해야 합니다."
  }
}

run "keep_main_without_analytics" {
  command = plan

  assert {
    condition = (
      keys(output.clusters) == ["main"] &&
      output.clusters.main.cluster_name == run.independent_cluster_keys.clusters.main.cluster_name &&
      output.clusters.main.node_group_names == run.independent_cluster_keys.clusters.main.node_group_names
    )
    error_message = "추가 클러스터를 제외해도 기존 클러스터와 노드 그룹의 키와 이름은 유지해야 합니다."
  }
}

run "reject_unknown_network" {
  command = plan

  variables {
    clusters = { main = merge(var.clusters.main, { network_key = "missing" }) }
  }

  expect_failures = [var.clusters]
}

run "reject_duplicate_cluster_name" {
  command = plan

  variables {
    clusters = merge(var.clusters, {
      duplicate = merge(var.clusters.main, {
        name              = upper(var.clusters.main.name)
        primary           = false
        service_ipv4_cidr = "172.28.0.0/16"
      })
    })
  }

  expect_failures = [var.clusters]
}
