# Tests for the Elastic Beanstalk IAM roles.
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

run "instance_role_is_assumed_by_ec2" {
  command = apply

  assert {
    condition     = aws_iam_role.instance_role.name == "web-app-eb-instance"
    error_message = "The instance role should be named <name>-eb-instance"
  }

  assert {
    condition     = one(one(data.aws_iam_policy_document.instance_assume.statement).principals).identifiers == toset(["ec2.amazonaws.com"])
    error_message = "Only EC2 should be able to assume the instance role"
  }
}

run "service_role_is_assumed_by_elastic_beanstalk" {
  command = apply

  assert {
    condition     = aws_iam_role.service_role.name == "web-app-eb-service"
    error_message = "The service role should be named <name>-eb-service"
  }

  assert {
    condition     = one(one(data.aws_iam_policy_document.service_assume.statement).principals).identifiers == toset(["elasticbeanstalk.amazonaws.com"])
    error_message = "Only Elastic Beanstalk should be able to assume the service role"
  }
}

run "roles_use_the_aws_managed_policies_beanstalk_documents" {
  command = apply

  assert {
    condition     = aws_iam_role_policy_attachment.eb.policy_arn == "arn:aws:iam::aws:policy/AWSElasticBeanstalkWebTier" && aws_iam_role_policy_attachment.eb.role == aws_iam_role.instance_role.name
    error_message = "The instance role should get the AWSElasticBeanstalkWebTier managed policy"
  }

  assert {
    condition     = aws_iam_role_policy_attachment.service_health.policy_arn == "arn:aws:iam::aws:policy/service-role/AWSElasticBeanstalkEnhancedHealth" && aws_iam_role_policy_attachment.service_health.role == aws_iam_role.service_role.name
    error_message = "The service role should get the AWSElasticBeanstalkEnhancedHealth managed policy"
  }
}

run "instance_profile_wraps_the_instance_role" {
  command = apply

  assert {
    condition     = aws_iam_instance_profile.eb.name == "web-app-eb-instance" && aws_iam_instance_profile.eb.role == aws_iam_role.instance_role.name
    error_message = "The instance profile should contain the instance role, by name"
  }
}

run "roles_and_profile_carry_the_callers_tags" {
  command = apply
  variables {
    tags = { team = "platform" }
  }

  assert {
    condition     = aws_iam_role.instance_role.tags["team"] == "platform" && aws_iam_role.service_role.tags["team"] == "platform" && aws_iam_instance_profile.eb.tags["team"] == "platform"
    error_message = "Both roles and the instance profile should carry the caller's tags"
  }
}

run "role_names_follow_the_app_name" {
  command = apply
  variables {
    name = "demo"
  }

  assert {
    condition     = aws_iam_role.instance_role.name == "demo-eb-instance" && aws_iam_role.service_role.name == "demo-eb-service" && aws_iam_instance_profile.eb.name == "demo-eb-instance"
    error_message = "Role and profile names should be built from var.name"
  }
}
