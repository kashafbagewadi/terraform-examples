# Tests for the outputs.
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

  # Distinct cname and endpoint_url values show which one the URL is built from.
  mock_resource "aws_elastic_beanstalk_environment" {
    defaults = {
      cname        = "web-app-dev.abc123.us-east-1.elasticbeanstalk.com"
      endpoint_url = "203.0.113.10"
    }
  }
}

variables {
  region       = "us-east-1"
  github_owner = "octocat"
  github_repo  = "simple-web-app"
}

run "environment_url_is_built_from_the_cname" {
  command = apply

  assert {
    condition     = output.environment_url == "http://web-app-dev.abc123.us-east-1.elasticbeanstalk.com"
    error_message = "The URL should be http:// plus the environment's cname"
  }

  # For a single-instance environment endpoint_url is a bare IP address.
  assert {
    condition     = !strcontains(output.environment_url, "203.0.113.10")
    error_message = "The URL should not use endpoint_url, which is the instance IP address"
  }
}

run "pipeline_name_output" {
  command = apply

  assert {
    condition     = output.pipeline_name == "web-app-pipeline"
    error_message = "pipeline_name should be the pipeline's name"
  }
}

run "artifact_bucket_output" {
  command = apply

  assert {
    condition     = output.artifact_bucket == "web-app-artifacts-123456789012"
    error_message = "artifact_bucket should be the artifact bucket's name"
  }
}

run "connection_outputs_are_exposed" {
  command = apply

  assert {
    condition     = output.github_connection_arn == "arn:aws:codeconnections:us-east-1:123456789012:connection/11111111-2222-3333-4444-555555555555"
    error_message = "github_connection_arn should be the connection's ARN"
  }

  assert {
    condition     = output.github_connection_status == "AVAILABLE"
    error_message = "github_connection_status should be the connection's status"
  }
}

run "outputs_follow_a_custom_name" {
  command = apply

  variables {
    name = "my-site"
  }

  assert {
    condition     = output.pipeline_name == "my-site-pipeline" && output.artifact_bucket == "my-site-artifacts-123456789012"
    error_message = "Outputs should follow var.name"
  }
}
