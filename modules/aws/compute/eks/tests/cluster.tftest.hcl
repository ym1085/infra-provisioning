mock_provider "aws" {
  override_during = plan

  override_resource {
    target = aws_iam_role.vpc_cni
    values = { arn = "arn:aws:iam::000000000000:role/test-dev-vpc-cni" }
  }

  mock_resource "aws_eks_cluster" {
    defaults = {
      arn = "arn:aws:eks:ap-northeast-2:000000000000:cluster/test-dev"
    }
  }

  mock_resource "aws_security_group" {
    defaults = {
      id = "sg-00000000000000001"
    }
  }
}

variables {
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

  name               = "test-dev"
  kubernetes_version = "1.36"
  vpc_id             = "vpc-00000000000000001"
  private_subnet_ids = ["subnet-00000000000000001", "subnet-00000000000000002"]
  service_ipv4_cidr  = "172.20.0.0/16"
  admin_role_arn     = "arn:aws:iam::000000000000:role/test-operator"
}

run "private_cluster" {
  command = plan

  assert {
    condition = (
      aws_eks_cluster.this.vpc_config[0].endpoint_private_access &&
      !aws_eks_cluster.this.vpc_config[0].endpoint_public_access &&
      aws_eks_cluster.this.vpc_config[0].subnet_ids == var.private_subnet_ids &&
      aws_eks_node_group.workers["workers"].subnet_ids == var.private_subnet_ids &&
      aws_eks_cluster.this.kubernetes_network_config[0].service_ipv4_cidr == var.service_ipv4_cidr
    )
    error_message = "클러스터와 노드에는 지정한 프라이빗 서브넷을 사용하고 API 공개 접근은 꺼야 합니다."
  }

  assert {
    condition = (
      aws_eks_cluster.this.access_config[0].authentication_mode == "API" &&
      !aws_eks_cluster.this.access_config[0].bootstrap_cluster_creator_admin_permissions &&
      aws_eks_access_policy_association.admin.principal_arn == var.admin_role_arn &&
      aws_eks_access_policy_association.admin.access_scope[0].type == "cluster"
    )
    error_message = "지정한 관리자 역할로 접근을 등록하고 클러스터 생성자의 자동 관리자 권한은 꺼야 합니다."
  }

  assert {
    condition = (
      aws_vpc_security_group_ingress_rule.api_from_admin.referenced_security_group_id == output.admin_security_group_id &&
      aws_vpc_security_group_ingress_rule.api_from_admin.security_group_id == output.cluster_security_group_id &&
      aws_vpc_security_group_egress_rule.admin_to_api.security_group_id == output.admin_security_group_id &&
      aws_vpc_security_group_egress_rule.admin_to_api.referenced_security_group_id == output.cluster_security_group_id &&
      alltrue([
        for rule in [aws_vpc_security_group_ingress_rule.api_from_admin, aws_vpc_security_group_egress_rule.admin_to_api] :
        rule.ip_protocol == "tcp" && rule.from_port == 443 && rule.to_port == 443
      ])
    )
    error_message = "관리자 보안 그룹에서 클러스터 보안 그룹으로 TCP 443만 허용해야 합니다."
  }

  assert {
    condition = (
      !aws_eks_cluster.this.bootstrap_self_managed_addons &&
      contains(keys(aws_eks_addon.bootstrap), "eks-pod-identity-agent") &&
      one(aws_eks_addon.vpc_cni.pod_identity_association).service_account == "aws-node" &&
      one(aws_eks_addon.vpc_cni.pod_identity_association).role_arn == aws_iam_role.vpc_cni.arn &&
      !contains(keys(aws_iam_role_policy_attachment.node), "AmazonEKS_CNI_Policy")
    )
    error_message = "VPC CNI 권한을 aws-node의 Pod Identity 역할로 분리해야 합니다."
  }
}

run "reject_repeated_subnet" {
  command = plan

  variables {
    private_subnet_ids = ["subnet-00000000000000001", "subnet-00000000000000001"]
  }

  expect_failures = [var.private_subnet_ids]
}

run "reject_public_service_network" {
  command = plan

  variables {
    service_ipv4_cidr = "203.0.113.0/24"
  }

  expect_failures = [var.service_ipv4_cidr]
}

run "reject_service_network_host_bits" {
  command = plan

  variables {
    service_ipv4_cidr = "172.20.1.0/16"
  }

  expect_failures = [var.service_ipv4_cidr]
}

run "reject_user_as_cluster_admin" {
  command = plan

  variables {
    admin_role_arn = "arn:aws:iam::000000000000:user/test-operator"
  }

  expect_failures = [var.admin_role_arn]
}

run "reject_service_range_extending_beyond_private_space" {
  command = plan

  variables {
    service_ipv4_cidr = "192.168.0.0/15"
  }

  expect_failures = [var.service_ipv4_cidr]
}

run "additional_node_group" {
  command = plan

  variables {
    node_groups = merge(var.node_groups, {
      batch = merge(var.node_groups.workers, {
        capacity_type  = "SPOT"
        instance_types = ["m5.large", "m5a.large"]
        min_size       = 0
        desired_size   = 0
        taints = {
          workload = { value = "batch", effect = "NO_SCHEDULE" }
          reserved = { effect = "NO_EXECUTE" }
        }
      })
    })
  }

  assert {
    condition = (
      length(aws_eks_node_group.workers) == 2 &&
      aws_eks_node_group.workers["batch"].capacity_type == "SPOT" &&
      aws_eks_node_group.workers["batch"].scaling_config[0].desired_size == 0 &&
      length(aws_eks_node_group.workers["workers"].taint) == 0 &&
      length(aws_eks_node_group.workers["batch"].taint) == 2 &&
      output.node_group_names["workers"] == "test-dev-workers" &&
      output.node_group_names["batch"] == "test-dev-batch"
    )
    error_message = "추가한 그룹의 용량과 taint는 기존 노드 그룹과 분리해야 합니다."
  }
}

run "reject_bad_scaling" {
  command = plan

  variables {
    node_groups = { workers = merge(var.node_groups.workers, { desired_size = 3 }) }
  }

  expect_failures = [var.node_groups]
}

run "reject_zero_workers_across_all_groups" {
  command = plan

  variables {
    node_groups = {
      workers = merge(var.node_groups.workers, { min_size = 0, desired_size = 0 })
      batch   = merge(var.node_groups.workers, { min_size = 0, desired_size = 0 })
    }
  }

  expect_failures = [var.node_groups]
}

run "reject_empty_node_groups" {
  command = plan

  variables {
    node_groups = {}
  }

  expect_failures = [var.node_groups]
}
