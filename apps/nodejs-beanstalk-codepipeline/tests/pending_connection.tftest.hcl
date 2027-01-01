# The GitHub connection is created PENDING and needs one manual authorization in
# the AWS console. A check block warns about it, and this test proves the check fires.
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
      connection_status = "PENDING"
    }
  }
}

variables {
  region       = "us-east-1"
  github_owner = "octocat"
  github_repo  = "simple-web-app"
}

run "pending_connection_is_flagged" {
  command         = apply
  expect_failures = [check.github_connection_authorized]
}
