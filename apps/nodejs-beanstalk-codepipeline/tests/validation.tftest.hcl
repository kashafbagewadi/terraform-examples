# Tests for the input validation rules.
# Run with: terraform test
# The AWS provider is mocked, so no credentials are needed and nothing is created.

mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
    }
  }

  mock_data "aws_elastic_beanstalk_solution_stack" {
    defaults = {
      name = "64bit Amazon Linux 2023 v6.11.12 running Node.js 24"
    }
  }

  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }

  # Role ARNs must look like ARNs because the pipeline validates role_arn.
  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::123456789012:role/mock-role"
    }
  }

  # A check on the connection's status needs a known value, so these tests run
  # as a mocked apply.
  mock_resource "aws_codeconnections_connection" {
    defaults = {
      arn               = "arn:aws:codeconnections:us-east-1:123456789012:connection/11111111-2222-3333-4444-555555555555"
      connection_status = "AVAILABLE"
    }
  }
}

variables {
  region       = "us-east-1"
  github_owner = "octocat"
  github_repo  = "simple-web-app"
}

run "valid_defaults" {
  command = apply
}

run "valid_custom_values" {
  command = apply
  variables {
    region                  = "eu-central-1"
    name                    = "my-node-app"
    github_owner            = "Some-Owner1"
    github_repo             = "my.repo_1"
    github_branch           = "release/1.0"
    node_major_version      = "24"
    instance_type           = "t3a.small"
    artifact_retention_days = 7
    tags                    = { team = "platform" }
  }
}

run "region_rejects_an_availability_zone" {
  command = plan
  variables {
    region = "us-east-1a"
  }
  expect_failures = [var.region]
}

run "region_rejects_no_hyphens" {
  command = plan
  variables {
    region = "useast1"
  }
  expect_failures = [var.region]
}

run "region_rejects_uppercase" {
  command = plan
  variables {
    region = "US-EAST-1"
  }
  expect_failures = [var.region]
}

run "region_rejects_empty" {
  command = plan
  variables {
    region = ""
  }
  expect_failures = [var.region]
}

run "name_rejects_empty" {
  command = plan
  variables {
    name = ""
  }
  expect_failures = [var.name]
}

run "name_rejects_two_characters" {
  command = plan
  variables {
    name = "ab"
  }
  expect_failures = [var.name]
}

run "name_rejects_thirty_one_characters" {
  command = plan
  variables {
    name = "abbbbbbbbbbbbbbbbbbbbbbbbbbbbbc"
  }
  expect_failures = [var.name]
}

run "name_rejects_uppercase" {
  command = plan
  variables {
    name = "Web"
  }
  expect_failures = [var.name]
}

run "name_rejects_leading_digit" {
  command = plan
  variables {
    name = "1app"
  }
  expect_failures = [var.name]
}

run "name_rejects_trailing_hyphen" {
  command = plan
  variables {
    name = "web-"
  }
  expect_failures = [var.name]
}

run "name_rejects_underscore" {
  command = plan
  variables {
    name = "web_app"
  }
  expect_failures = [var.name]
}

run "github_owner_rejects_empty" {
  command = plan
  variables {
    github_owner = ""
  }
  expect_failures = [var.github_owner]
}

run "github_owner_rejects_leading_hyphen" {
  command = plan
  variables {
    github_owner = "-octocat"
  }
  expect_failures = [var.github_owner]
}

run "github_owner_rejects_trailing_hyphen" {
  command = plan
  variables {
    github_owner = "octocat-"
  }
  expect_failures = [var.github_owner]
}

run "github_owner_rejects_double_hyphen" {
  command = plan
  variables {
    github_owner = "octo--cat"
  }
  expect_failures = [var.github_owner]
}

run "github_owner_rejects_underscore" {
  command = plan
  variables {
    github_owner = "octo_cat"
  }
  expect_failures = [var.github_owner]
}

run "github_owner_rejects_forty_characters" {
  command = plan
  variables {
    github_owner = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
  }
  expect_failures = [var.github_owner]
}

run "github_repo_rejects_empty" {
  command = plan
  variables {
    github_repo = ""
  }
  expect_failures = [var.github_repo]
}

run "github_repo_rejects_single_dot" {
  command = plan
  variables {
    github_repo = "."
  }
  expect_failures = [var.github_repo]
}

run "github_repo_rejects_double_dot" {
  command = plan
  variables {
    github_repo = ".."
  }
  expect_failures = [var.github_repo]
}

run "github_repo_rejects_space" {
  command = plan
  variables {
    github_repo = "a b"
  }
  expect_failures = [var.github_repo]
}

run "github_repo_rejects_slash" {
  command = plan
  variables {
    github_repo = "a/b"
  }
  expect_failures = [var.github_repo]
}

run "github_repo_rejects_over_100_characters" {
  command = plan
  variables {
    github_repo = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
  }
  expect_failures = [var.github_repo]
}

run "github_branch_rejects_empty" {
  command = plan
  variables {
    github_branch = ""
  }
  expect_failures = [var.github_branch]
}

run "github_branch_rejects_leading_slash" {
  command = plan
  variables {
    github_branch = "/main"
  }
  expect_failures = [var.github_branch]
}

run "github_branch_rejects_trailing_slash" {
  command = plan
  variables {
    github_branch = "main/"
  }
  expect_failures = [var.github_branch]
}

run "github_branch_rejects_space" {
  command = plan
  variables {
    github_branch = "my branch"
  }
  expect_failures = [var.github_branch]
}

run "node_major_version_rejects_empty" {
  command = plan
  variables {
    node_major_version = ""
  }
  expect_failures = [var.node_major_version]
}

run "node_major_version_rejects_one_digit" {
  command = plan
  variables {
    node_major_version = "2"
  }
  expect_failures = [var.node_major_version]
}

run "node_major_version_rejects_three_digits" {
  command = plan
  variables {
    node_major_version = "220"
  }
  expect_failures = [var.node_major_version]
}

run "node_major_version_rejects_v_prefix" {
  command = plan
  variables {
    node_major_version = "v22"
  }
  expect_failures = [var.node_major_version]
}

run "node_major_version_rejects_dotted" {
  command = plan
  variables {
    node_major_version = "22.1"
  }
  expect_failures = [var.node_major_version]
}

run "instance_type_rejects_empty" {
  command = plan
  variables {
    instance_type = ""
  }
  expect_failures = [var.instance_type]
}

run "instance_type_rejects_no_size" {
  command = plan
  variables {
    instance_type = "t3"
  }
  expect_failures = [var.instance_type]
}

run "instance_type_rejects_no_family" {
  command = plan
  variables {
    instance_type = ".micro"
  }
  expect_failures = [var.instance_type]
}

run "instance_type_rejects_uppercase" {
  command = plan
  variables {
    instance_type = "T3.micro"
  }
  expect_failures = [var.instance_type]
}

run "instance_type_rejects_space" {
  command = plan
  variables {
    instance_type = "t3 micro"
  }
  expect_failures = [var.instance_type]
}

run "artifact_retention_days_rejects_zero" {
  command = plan
  variables {
    artifact_retention_days = 0
  }
  expect_failures = [var.artifact_retention_days]
}

run "artifact_retention_days_rejects_negative" {
  command = plan
  variables {
    artifact_retention_days = -1
  }
  expect_failures = [var.artifact_retention_days]
}

run "artifact_retention_days_rejects_fraction" {
  command = plan
  variables {
    artifact_retention_days = 1.5
  }
  expect_failures = [var.artifact_retention_days]
}
