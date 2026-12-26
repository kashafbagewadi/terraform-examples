# Tests for the resources this example creates: the VPC wiring, the IAM roles
# and the EKS cluster.
# Run with: terraform test
# The AWS provider is mocked, so no AWS credentials or real resources are needed.

mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["us-east-1a", "us-east-1b", "us-east-1c"]
    }
  }

  mock_data "aws_region" {
    defaults = {
      region = "us-east-1"
    }
  }

  # A mocked policy document would otherwise return a random string, which
  # aws_iam_role rejects as invalid JSON.
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }

  # aws_eks_cluster checks that role_arn looks like an ARN when it is applied.
  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::123456789012:role/mock-role"
    }
  }

  # Values EKS would return after creating the cluster (used by the output tests).
  mock_resource "aws_eks_cluster" {
    defaults = {
      endpoint = "https://mock.gr7.us-east-1.eks.amazonaws.com"
      certificate_authority = [
        { data = "bW9jay1jYQ==" }
      ]
    }
  }
}

variables {
  region              = "us-east-1"
  name                = "demo"
  kubernetes_version  = "1.33"
  public_access_cidrs = ["203.0.113.5/32"]
}

# ---------------------------------------------------------------- VPC

run "vpc_has_two_public_and_two_private_subnets_and_one_nat" {
  command = plan

  assert {
    condition     = length(module.vpc.public_subnet_ids) == 2 && length(module.vpc.private_subnet_ids) == 2
    error_message = "The default layout should have two public and two private subnets"
  }

  assert {
    condition     = length(module.vpc.nat_gateway_ids) == 1
    error_message = "Nodes in private subnets need exactly one NAT Gateway to reach the internet"
  }
}

run "subnet_cidrs_are_passed_to_the_vpc_module" {
  command = plan
  variables {
    public_subnet_cidrs  = ["10.0.0.0/24", "10.0.1.0/24", "10.0.2.0/24"]
    private_subnet_cidrs = ["10.0.10.0/24", "10.0.11.0/24", "10.0.12.0/24"]
  }

  assert {
    condition     = length(module.vpc.public_subnet_ids) == 3 && length(module.vpc.private_subnet_ids) == 3
    error_message = "One subnet should be created per CIDR"
  }
}

run "vpc_cidr_is_passed_to_the_vpc_module" {
  command = plan
  variables {
    vpc_cidr             = "172.16.0.0/16"
    public_subnet_cidrs  = ["172.16.0.0/24", "172.16.1.0/24"]
    private_subnet_cidrs = ["172.16.10.0/24", "172.16.11.0/24"]
  }

  assert {
    condition     = module.vpc.vpc_cidr_block == "172.16.0.0/16"
    error_message = "vpc_cidr should reach the VPC module"
  }
}

# ---------------------------------------------------------------- IAM

run "cluster_role_is_named_after_the_cluster_and_tagged" {
  command = plan
  variables {
    tags = { Project = "demo" }
  }

  assert {
    condition     = aws_iam_role.cluster.name == "demo-eks-cluster" && aws_iam_role.cluster.tags["Project"] == "demo"
    error_message = "The cluster role should be named <name>-eks-cluster and carry the caller's tags"
  }
}

run "cluster_role_can_only_be_assumed_by_eks" {
  command = plan

  assert {
    condition     = contains(tolist(tolist(data.aws_iam_policy_document.cluster_assume.statement)[0].principals)[0].identifiers, "eks.amazonaws.com")
    error_message = "The cluster role should trust eks.amazonaws.com"
  }
}

run "cluster_role_has_the_eks_cluster_policy" {
  command = plan

  assert {
    condition     = aws_iam_role_policy_attachment.cluster.policy_arn == "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"
    error_message = "The cluster role needs AmazonEKSClusterPolicy"
  }
}

run "node_role_is_named_after_the_cluster_and_tagged" {
  command = plan
  variables {
    tags = { Project = "demo" }
  }

  assert {
    condition     = aws_iam_role.node.name == "demo-eks-node" && aws_iam_role.node.tags["Project"] == "demo"
    error_message = "The node role should be named <name>-eks-node and carry the caller's tags"
  }
}

run "node_role_can_only_be_assumed_by_ec2" {
  command = plan

  assert {
    condition     = contains(tolist(tolist(data.aws_iam_policy_document.node_assume.statement)[0].principals)[0].identifiers, "ec2.amazonaws.com")
    error_message = "The node role should trust ec2.amazonaws.com"
  }
}

run "node_role_has_the_three_required_policies" {
  command = plan

  assert {
    condition = toset(keys(aws_iam_role_policy_attachment.node)) == toset([
      "AmazonEKSWorkerNodePolicy",
      "AmazonEKS_CNI_Policy",
      "AmazonEC2ContainerRegistryReadOnly",
    ])
    error_message = "The node role needs the worker node, CNI and ECR read-only policies"
  }

  assert {
    condition     = aws_iam_role_policy_attachment.node["AmazonEKS_CNI_Policy"].policy_arn == "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy"
    error_message = "Each attachment should use the matching AWS-managed policy ARN"
  }
}

# ---------------------------------------------------------------- cluster

run "cluster_uses_the_name_and_version_from_the_variables" {
  command = plan
  variables {
    name               = "my-eks"
    kubernetes_version = "1.34"
  }

  assert {
    condition     = aws_eks_cluster.this.name == "my-eks" && aws_eks_cluster.this.version == "1.34"
    error_message = "name and kubernetes_version should reach the cluster"
  }
}

# Subnet IDs are unknown until apply, so this one test uses a mocked apply.
# Nothing real is created: the provider is mocked.
run "cluster_is_placed_in_the_private_subnets" {
  command = apply

  assert {
    condition     = toset(aws_eks_cluster.this.vpc_config[0].subnet_ids) == toset(module.vpc.private_subnet_ids)
    error_message = "The control plane should use exactly the private subnets of the VPC"
  }

  assert {
    condition     = length(module.vpc.private_subnet_ids) == 2
    error_message = "The default layout should have two private subnets"
  }
}

run "cluster_endpoint_is_public_for_your_ip_only_and_private_for_the_nodes" {
  command = plan
  variables {
    public_access_cidrs = ["203.0.113.5/32", "198.51.100.0/24"]
  }

  assert {
    condition     = aws_eks_cluster.this.vpc_config[0].endpoint_public_access == true
    error_message = "The public endpoint should be on so kubectl works from your machine"
  }

  assert {
    condition     = toset(aws_eks_cluster.this.vpc_config[0].public_access_cidrs) == toset(["203.0.113.5/32", "198.51.100.0/24"])
    error_message = "public_access_cidrs should limit who can reach the public endpoint"
  }

  assert {
    condition     = aws_eks_cluster.this.vpc_config[0].endpoint_private_access == true
    error_message = "Private access must be on, or nodes behind the NAT are blocked by public_access_cidrs and cannot join"
  }
}

run "cluster_uses_access_entries_and_makes_the_creator_admin" {
  command = plan

  assert {
    condition     = aws_eks_cluster.this.access_config[0].authentication_mode == "API"
    error_message = "The cluster should use EKS access entries, not the aws-auth ConfigMap"
  }

  assert {
    condition     = aws_eks_cluster.this.access_config[0].bootstrap_cluster_creator_admin_permissions == true
    error_message = "The creator should be cluster admin so kubectl works after apply"
  }
}

run "cluster_avoids_paid_extended_support" {
  command = plan

  assert {
    condition     = aws_eks_cluster.this.upgrade_policy[0].support_type == "STANDARD"
    error_message = "support_type should be STANDARD so the cluster upgrades instead of entering paid extended support"
  }
}

run "cluster_logging_is_off_by_default" {
  command = plan

  assert {
    condition     = length(aws_eks_cluster.this.enabled_cluster_log_types) == 0
    error_message = "No log types should be enabled by default, because CloudWatch logs cost money"
  }
}

run "cluster_log_types_are_passed_through" {
  command = plan
  variables {
    enabled_cluster_log_types = ["api", "audit"]
  }

  assert {
    condition     = toset(aws_eks_cluster.this.enabled_cluster_log_types) == toset(["api", "audit"])
    error_message = "enabled_cluster_log_types should reach the cluster"
  }
}

run "cluster_is_tagged" {
  command = plan
  variables {
    tags = { Project = "demo" }
  }

  assert {
    condition     = aws_eks_cluster.this.tags["Project"] == "demo"
    error_message = "Caller tags should reach the cluster"
  }
}

# ---------------------------------------------------------------- node group

run "node_group_is_named_after_the_cluster" {
  command = plan

  assert {
    condition     = aws_eks_node_group.this.node_group_name == "demo-nodes" && aws_eks_node_group.this.cluster_name == "demo"
    error_message = "The node group should be named <name>-nodes and belong to the cluster"
  }
}

run "node_group_scaling_uses_the_defaults" {
  command = plan

  assert {
    condition = (
      aws_eks_node_group.this.scaling_config[0].min_size == 1 &&
      aws_eks_node_group.this.scaling_config[0].desired_size == 2 &&
      aws_eks_node_group.this.scaling_config[0].max_size == 3
    )
    error_message = "Defaults should be min 1, desired 2, max 3"
  }
}

run "node_group_scaling_is_passed_through" {
  command = plan
  variables {
    node_min_size     = 2
    node_desired_size = 4
    node_max_size     = 6
  }

  assert {
    condition = (
      aws_eks_node_group.this.scaling_config[0].min_size == 2 &&
      aws_eks_node_group.this.scaling_config[0].desired_size == 4 &&
      aws_eks_node_group.this.scaling_config[0].max_size == 6
    )
    error_message = "The three node size variables should reach scaling_config"
  }
}

run "node_group_instance_types_are_passed_through" {
  command = plan
  variables {
    node_instance_types = ["t3.large", "t3a.large"]
  }

  assert {
    condition     = toset(aws_eks_node_group.this.instance_types) == toset(["t3.large", "t3a.large"])
    error_message = "node_instance_types should reach the node group"
  }
}

run "node_group_uses_an_x86_image_and_on_demand_capacity" {
  command = plan

  assert {
    condition     = aws_eks_node_group.this.ami_type == "AL2023_x86_64_STANDARD" && aws_eks_node_group.this.capacity_type == "ON_DEMAND"
    error_message = "The node group should use the AL2023 x86 image on on-demand capacity"
  }
}

run "node_group_is_tagged" {
  command = plan
  variables {
    tags = { Project = "demo" }
  }

  assert {
    condition     = aws_eks_node_group.this.tags["Project"] == "demo"
    error_message = "Caller tags should reach the node group"
  }
}

# Subnet IDs are unknown until apply, so this test uses a mocked apply.
run "node_group_runs_in_the_private_subnets" {
  command = apply

  assert {
    condition     = toset(aws_eks_node_group.this.subnet_ids) == toset(module.vpc.private_subnet_ids)
    error_message = "Nodes should run in the private subnets, not the public ones"
  }
}

# ---------------------------------------------------------------- outputs

run "kubeconfig_command_uses_the_region_and_cluster_name" {
  command = plan
  variables {
    region = "eu-west-1"
    name   = "my-eks"
  }

  assert {
    condition     = output.update_kubeconfig_command == "aws eks update-kubeconfig --region eu-west-1 --name my-eks"
    error_message = "The command should name the region and the cluster"
  }

  assert {
    condition     = output.cluster_name == "my-eks"
    error_message = "cluster_name should be the cluster's name"
  }
}

# Endpoint and certificate only exist after the cluster is created, so this
# test uses a mocked apply with known values.
run "cluster_endpoint_and_certificate_are_exposed" {
  command = apply

  assert {
    condition     = output.cluster_endpoint == "https://mock.gr7.us-east-1.eks.amazonaws.com"
    error_message = "cluster_endpoint should be the cluster's endpoint"
  }

  assert {
    condition     = output.cluster_certificate_authority_data == "bW9jay1jYQ=="
    error_message = "cluster_certificate_authority_data should be the cluster's CA data"
  }
}

run "vpc_outputs_are_passed_through" {
  command = apply

  assert {
    condition     = output.vpc_id == module.vpc.vpc_id && toset(output.private_subnet_ids) == toset(module.vpc.private_subnet_ids)
    error_message = "vpc_id and private_subnet_ids should come from the VPC module"
  }

  assert {
    condition     = length(output.private_subnet_ids) == 2
    error_message = "The default layout should expose two private subnets"
  }
}
