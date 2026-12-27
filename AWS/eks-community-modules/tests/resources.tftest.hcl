# Tests for what this example builds with the community VPC and EKS modules.
# Run with: terraform test
# The AWS provider is mocked, so no AWS credentials or real resources are needed.
#
# A root test can only read module OUTPUTS, not the resources inside a module.
# So these tests check the layout and settings that the modules expose, and the
# wiring of our own outputs. Settings with no module output (for example the
# public endpoint CIDRs) can only be checked by reading eks.tf.

mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["us-east-1a", "us-east-1b", "us-east-1c"]
    }
  }

  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
      arn        = "arn:aws:iam::123456789012:user/mock"
      user_id    = "AIDAMOCK"
    }
  }

  mock_data "aws_partition" {
    defaults = {
      partition          = "aws"
      dns_suffix         = "amazonaws.com"
      reverse_dns_prefix = "com.amazonaws"
    }
  }

  mock_data "aws_iam_session_context" {
    defaults = {
      issuer_arn = "arn:aws:iam::123456789012:user/mock"
    }
  }

  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
}

variables {
  region              = "us-east-1"
  name                = "demo"
  kubernetes_version  = "1.37"
  public_access_cidrs = ["203.0.113.5/32"]
}

# ---------------------------------------------------------------- VPC

run "vpc_has_two_public_and_two_private_subnets_and_one_nat" {
  command = plan

  assert {
    condition     = length(module.vpc.public_subnets) == 2 && length(module.vpc.private_subnets) == 2
    error_message = "The default layout should have two public and two private subnets"
  }

  assert {
    condition     = length(module.vpc.natgw_ids) == 1
    error_message = "Nodes in private subnets need exactly one NAT Gateway to reach the internet"
  }
}

run "subnets_are_placed_in_the_first_azs_of_the_region" {
  command = plan

  assert {
    condition     = toset(module.vpc.azs) == toset(["us-east-1a", "us-east-1b"])
    error_message = "Two subnets per tier should use the first two AZs"
  }
}

run "subnet_and_vpc_cidrs_are_passed_to_the_vpc_module" {
  command = plan
  variables {
    vpc_cidr             = "172.16.0.0/16"
    public_subnet_cidrs  = ["172.16.0.0/24", "172.16.1.0/24", "172.16.2.0/24"]
    private_subnet_cidrs = ["172.16.10.0/24", "172.16.11.0/24", "172.16.12.0/24"]
  }

  assert {
    condition     = module.vpc.vpc_cidr_block == "172.16.0.0/16"
    error_message = "vpc_cidr should reach the VPC module"
  }

  assert {
    condition     = toset(module.vpc.private_subnets_cidr_blocks) == toset(["172.16.10.0/24", "172.16.11.0/24", "172.16.12.0/24"])
    error_message = "private_subnet_cidrs should reach the VPC module"
  }

  assert {
    condition     = length(module.vpc.azs) == 3
    error_message = "Three subnets per tier should use three AZs"
  }
}

run "region_with_too_few_azs_is_rejected_with_a_clear_message" {
  command = plan
  variables {
    public_subnet_cidrs  = ["10.0.0.0/24", "10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
    private_subnet_cidrs = ["10.0.10.0/24", "10.0.11.0/24"]
  }
  expect_failures = [data.aws_availability_zones.available]
}

# ---------------------------------------------------------------- EKS

run "cluster_uses_the_name_and_version_from_the_variables" {
  command = plan
  variables {
    name               = "my-eks"
    kubernetes_version = "1.36"
  }

  assert {
    condition     = module.eks.cluster_name == "my-eks" && module.eks.cluster_version == "1.36"
    error_message = "name and kubernetes_version should reach the EKS module"
  }
}

run "core_addons_are_installed" {
  command = plan

  assert {
    condition     = toset(keys(module.eks.cluster_addons)) == toset(["coredns", "kube-proxy", "vpc-cni"])
    error_message = "The EKS module installs no add-ons unless asked, and nodes never become Ready without the VPC CNI, kube-proxy and CoreDNS"
  }
}

run "one_managed_node_group_named_nodes" {
  command = plan

  assert {
    condition     = toset(keys(module.eks.eks_managed_node_groups)) == toset(["nodes"])
    error_message = "There should be exactly one managed node group, called nodes"
  }
}

# ---------------------------------------------------------------- outputs
# The modules are replaced with fixed outputs so the test checks only that our
# outputs read the right module outputs.

run "outputs_read_from_the_modules" {
  command = plan
  variables {
    region = "eu-west-1"
  }

  override_module {
    target = module.eks
    outputs = {
      cluster_name                       = "mock-cluster"
      cluster_endpoint                   = "https://mock.gr7.eu-west-1.eks.amazonaws.com"
      cluster_certificate_authority_data = "bW9jay1jYQ=="
    }
  }

  override_module {
    target = module.vpc
    outputs = {
      vpc_id          = "vpc-0123456789abcdef0"
      private_subnets = ["subnet-aaaa", "subnet-bbbb"]
    }
  }

  assert {
    condition     = output.cluster_name == "mock-cluster"
    error_message = "cluster_name should come from the EKS module"
  }

  assert {
    condition     = output.cluster_endpoint == "https://mock.gr7.eu-west-1.eks.amazonaws.com"
    error_message = "cluster_endpoint should come from the EKS module"
  }

  assert {
    condition     = output.cluster_certificate_authority_data == "bW9jay1jYQ=="
    error_message = "cluster_certificate_authority_data should come from the EKS module"
  }

  assert {
    condition     = output.update_kubeconfig_command == "aws eks update-kubeconfig --region eu-west-1 --name mock-cluster"
    error_message = "The kubeconfig command should use the region and the cluster name from the module"
  }

  assert {
    condition     = output.vpc_id == "vpc-0123456789abcdef0" && output.private_subnet_ids == ["subnet-aaaa", "subnet-bbbb"]
    error_message = "vpc_id and private_subnet_ids should come from the VPC module"
  }
}
