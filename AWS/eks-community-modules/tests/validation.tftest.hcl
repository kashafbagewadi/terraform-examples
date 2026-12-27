# Tests for the input validation rules in variables.tf.
# Run with: terraform test
# The AWS provider is mocked, so no AWS credentials or real resources are needed.
# The inputs are the same as in AWS/eks, so the same rules are tested here.

mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["us-east-1a", "us-east-1b", "us-east-1c"]
    }
  }

  # The community modules read the caller identity and partition, and build
  # IAM policies. Mocked values must look real or the provider rejects them.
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
  kubernetes_version  = "1.33"
  public_access_cidrs = ["203.0.113.5/32"]
}

# ---------------------------------------------------------------- accepted values

run "valid_defaults" {
  command = plan

  assert {
    condition     = var.node_min_size == 1 && var.node_desired_size == 2 && var.node_max_size == 3
    error_message = "Defaults should be min 1, desired 2, max 3"
  }
}

run "valid_custom_values" {
  command = plan
  variables {
    region                    = "eu-central-1"
    name                      = "my-eks"
    kubernetes_version        = "1.34"
    vpc_cidr                  = "172.16.0.0/16"
    public_subnet_cidrs       = ["172.16.0.0/24", "172.16.1.0/24", "172.16.2.0/24"]
    private_subnet_cidrs      = ["172.16.10.0/24", "172.16.11.0/24", "172.16.12.0/24"]
    public_access_cidrs       = ["203.0.113.5/32", "198.51.100.0/24"]
    node_instance_types       = ["t3.large", "t3a.large"]
    node_min_size             = 2
    node_desired_size         = 2
    node_max_size             = 2
    enabled_cluster_log_types = ["api", "audit"]
    tags                      = { Project = "demo" }
  }

  assert {
    condition     = var.node_min_size == 2
    error_message = "Custom values should be accepted"
  }
}

# ---------------------------------------------------------------- region

run "region_is_an_availability_zone" {
  command = plan
  variables {
    region = "us-east-1a"
  }
  expect_failures = [var.region]
}

run "region_uppercase" {
  command = plan
  variables {
    region = "US-EAST-1"
  }
  expect_failures = [var.region]
}

# ---------------------------------------------------------------- name

run "name_too_short" {
  command = plan
  variables {
    name = "a"
  }
  expect_failures = [var.name]
}

run "name_too_long" {
  command = plan
  variables {
    name = "this-name-is-definitely-longer-than-32-characters"
  }
  expect_failures = [var.name]
}

run "name_starts_with_hyphen" {
  command = plan
  variables {
    name = "-demo"
  }
  expect_failures = [var.name]
}

run "name_with_underscore" {
  command = plan
  variables {
    name = "my_cluster"
  }
  expect_failures = [var.name]
}

# ---------------------------------------------------------------- kubernetes_version

run "kubernetes_version_with_v_prefix" {
  command = plan
  variables {
    kubernetes_version = "v1.33"
  }
  expect_failures = [var.kubernetes_version]
}

run "kubernetes_version_with_patch" {
  command = plan
  variables {
    kubernetes_version = "1.33.1"
  }
  expect_failures = [var.kubernetes_version]
}

run "kubernetes_version_one_digit" {
  command = plan
  variables {
    kubernetes_version = "1.3"
  }
  expect_failures = [var.kubernetes_version]
}

# ---------------------------------------------------------------- subnets

run "public_subnets_fewer_than_two" {
  command = plan
  variables {
    public_subnet_cidrs = ["10.0.0.0/24"]
  }
  expect_failures = [var.public_subnet_cidrs]
}

run "public_subnet_invalid_cidr" {
  command = plan
  variables {
    public_subnet_cidrs = ["10.0.0.0/24", "not-a-cidr"]
  }
  expect_failures = [var.public_subnet_cidrs]
}

run "public_subnet_not_a_slash_24" {
  command = plan
  variables {
    public_subnet_cidrs = ["10.0.0.0/24", "10.0.2.0/23"]
  }
  expect_failures = [var.public_subnet_cidrs]
}

run "public_subnet_outside_vpc" {
  command = plan
  variables {
    public_subnet_cidrs = ["10.0.0.0/24", "192.168.1.0/24"]
  }
  expect_failures = [var.public_subnet_cidrs]
}

run "private_subnets_fewer_than_two" {
  command = plan
  variables {
    private_subnet_cidrs = ["10.0.10.0/24"]
  }
  expect_failures = [var.private_subnet_cidrs]
}

run "private_subnet_invalid_cidr" {
  command = plan
  variables {
    private_subnet_cidrs = ["10.0.10.0/24", "300.0.0.0/24"]
  }
  expect_failures = [var.private_subnet_cidrs]
}

run "private_subnet_not_a_slash_24" {
  command = plan
  variables {
    private_subnet_cidrs = ["10.0.10.0/24", "10.0.12.0/25"]
  }
  expect_failures = [var.private_subnet_cidrs]
}

run "private_subnet_outside_vpc" {
  command = plan
  variables {
    private_subnet_cidrs = ["10.0.10.0/24", "192.168.2.0/24"]
  }
  expect_failures = [var.private_subnet_cidrs]
}

# ---------------------------------------------------------------- public_access_cidrs

run "public_access_empty" {
  command = plan
  variables {
    public_access_cidrs = []
  }
  expect_failures = [var.public_access_cidrs]
}

run "public_access_open_to_internet" {
  command = plan
  variables {
    public_access_cidrs = ["0.0.0.0/0"]
  }
  expect_failures = [var.public_access_cidrs]
}

run "public_access_open_to_internet_among_others" {
  command = plan
  variables {
    public_access_cidrs = ["203.0.113.5/32", "0.0.0.0/0"]
  }
  expect_failures = [var.public_access_cidrs]
}

run "public_access_bare_ip_without_prefix" {
  command = plan
  variables {
    public_access_cidrs = ["203.0.113.5"]
  }
  expect_failures = [var.public_access_cidrs]
}

# ---------------------------------------------------------------- nodes

run "node_instance_types_empty" {
  command = plan
  variables {
    node_instance_types = []
  }
  expect_failures = [var.node_instance_types]
}

run "node_min_size_zero" {
  command = plan
  variables {
    node_min_size     = 0
    node_desired_size = 1
  }
  expect_failures = [var.node_min_size]
}

run "node_max_size_zero" {
  command = plan
  variables {
    node_max_size = 0
  }
  expect_failures = [var.node_max_size]
}

run "node_desired_below_min" {
  command = plan
  variables {
    node_min_size     = 3
    node_desired_size = 2
    node_max_size     = 3
  }
  expect_failures = [var.node_desired_size]
}

run "node_desired_above_max" {
  command = plan
  variables {
    node_min_size     = 1
    node_desired_size = 4
    node_max_size     = 3
  }
  expect_failures = [var.node_desired_size]
}

# ---------------------------------------------------------------- logging

run "cluster_log_type_unknown" {
  command = plan
  variables {
    enabled_cluster_log_types = ["api", "everything"]
  }
  expect_failures = [var.enabled_cluster_log_types]
}
