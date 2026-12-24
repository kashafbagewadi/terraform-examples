# Tests for the input validation rules in variables.tf.
# Run with: terraform test
# The AWS provider is mocked, so no AWS credentials or real resources are needed.

mock_provider "aws" {}

run "valid_defaults_create_three_instances" {
  command = plan

  assert {
    condition     = length(module.ec2_instance) == 3
    error_message = "Default instance_names should create three instances"
  }
}

run "valid_custom_names" {
  command = plan
  variables {
    instance_names = ["api", "worker"]
  }

  assert {
    condition     = length(module.ec2_instance) == 2
    error_message = "One instance should be created per entry in instance_names"
  }
}

run "instance_names_empty" {
  command = plan
  variables {
    instance_names = []
  }
  expect_failures = [var.instance_names]
}

run "instance_names_invalid_characters" {
  command = plan
  variables {
    instance_names = ["Web 1"]
  }
  expect_failures = [var.instance_names]
}

run "ami_invalid" {
  command = plan
  variables {
    ami = "ubuntu"
  }
  expect_failures = [var.ami]
}

run "instance_type_invalid" {
  command = plan
  variables {
    instance_type = "big"
  }
  expect_failures = [var.instance_type]
}

run "env_invalid" {
  command = plan
  variables {
    env = "Dev Environment"
  }
  expect_failures = [var.env]
}

run "region_invalid" {
  command = plan
  variables {
    region = "useast1"
  }
  expect_failures = [var.region]
}
