# Tests for the Elastic Beanstalk application and environment.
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

run "application_and_environment_are_named_after_the_app" {
  command = apply

  assert {
    condition     = aws_elastic_beanstalk_application.this.name == "web-app"
    error_message = "The application should be named var.name"
  }

  assert {
    condition     = aws_elastic_beanstalk_environment.this.name == "web-app-dev" && aws_elastic_beanstalk_environment.this.application == "web-app"
    error_message = "The environment should be <name>-dev and belong to the application"
  }
}

run "platform_is_looked_up_not_hardcoded" {
  command = apply

  assert {
    condition     = aws_elastic_beanstalk_environment.this.solution_stack_name == "64bit Amazon Linux 2023 v6.11.12 running Node.js 24"
    error_message = "The environment should use the platform the data source found"
  }

  assert {
    condition     = data.aws_elastic_beanstalk_solution_stack.node.most_recent == true
    error_message = "The lookup should pick the newest matching platform version"
  }
}

run "platform_pattern_matches_only_the_chosen_node_branch_on_al2023" {
  command = apply

  assert {
    condition     = can(regex(data.aws_elastic_beanstalk_solution_stack.node.name_regex, "64bit Amazon Linux 2023 v6.11.12 running Node.js 24"))
    error_message = "The pattern should match a Node.js 24 Amazon Linux 2023 platform"
  }

  assert {
    condition = !anytrue([
      can(regex(data.aws_elastic_beanstalk_solution_stack.node.name_regex, "64bit Amazon Linux 2023 v6.11.12 running Node.js 22")),
      can(regex(data.aws_elastic_beanstalk_solution_stack.node.name_regex, "64bit Amazon Linux 2023 v6.11.12 running Node.js 240")),
      can(regex(data.aws_elastic_beanstalk_solution_stack.node.name_regex, "64bit Amazon Linux 2 v5.9.0 running Node.js 24")),
      can(regex(data.aws_elastic_beanstalk_solution_stack.node.name_regex, "64bit Amazon Linux 2023 v6.11.12 running Python 3.13")),
    ])
    error_message = "The pattern must not match another Node.js branch, an older Amazon Linux or another language"
  }
}

run "node_version_variable_changes_the_platform_pattern" {
  command = apply
  variables {
    node_major_version = "22"
  }

  assert {
    condition     = can(regex(data.aws_elastic_beanstalk_solution_stack.node.name_regex, "64bit Amazon Linux 2023 v6.11.12 running Node.js 22")) && !can(regex(data.aws_elastic_beanstalk_solution_stack.node.name_regex, "64bit Amazon Linux 2023 v6.11.12 running Node.js 24"))
    error_message = "node_major_version should choose the platform branch"
  }
}

run "environment_is_a_single_instance_with_enhanced_health" {
  command = apply

  assert {
    condition     = one([for s in aws_elastic_beanstalk_environment.this.setting : s.value if s.namespace == "aws:elasticbeanstalk:environment" && s.name == "EnvironmentType"]) == "SingleInstance"
    error_message = "The environment should be a single instance, which avoids paying for a load balancer"
  }

  assert {
    condition     = one([for s in aws_elastic_beanstalk_environment.this.setting : s.value if s.namespace == "aws:elasticbeanstalk:healthreporting:system" && s.name == "SystemType"]) == "enhanced"
    error_message = "Enhanced health reporting should be on"
  }
}

run "environment_uses_the_roles_created_here" {
  command = apply

  assert {
    condition     = one([for s in aws_elastic_beanstalk_environment.this.setting : s.value if s.namespace == "aws:elasticbeanstalk:environment" && s.name == "ServiceRole"]) == aws_iam_role.service_role.name
    error_message = "The ServiceRole setting should be the service role created here"
  }

  assert {
    condition     = one([for s in aws_elastic_beanstalk_environment.this.setting : s.value if s.namespace == "aws:autoscaling:launchconfiguration" && s.name == "IamInstanceProfile"]) == aws_iam_instance_profile.eb.name
    error_message = "The IamInstanceProfile setting should be the instance profile created here"
  }
}

run "instance_type_follows_the_variable" {
  command = apply
  variables {
    instance_type = "t3a.small"
  }

  assert {
    condition     = one([for s in aws_elastic_beanstalk_environment.this.setting : s.value if s.namespace == "aws:ec2:instances" && s.name == "InstanceTypes"]) == "t3a.small"
    error_message = "instance_type should reach the InstanceTypes setting"
  }
}

run "application_and_environment_carry_the_callers_tags" {
  command = apply
  variables {
    tags = { team = "platform" }
  }

  assert {
    condition     = aws_elastic_beanstalk_application.this.tags["team"] == "platform" && aws_elastic_beanstalk_environment.this.tags["team"] == "platform"
    error_message = "The application and the environment should carry the caller's tags"
  }
}
