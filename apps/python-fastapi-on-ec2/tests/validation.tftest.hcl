# Tests for the input validation rules in variables.tf.
# Run with: terraform test
# The AWS provider is mocked, so no AWS credentials or real resources are needed.

mock_provider "aws" {}

variables {
  myIP = "203.0.113.5/32"
}

run "valid_defaults" {
  command = plan

  assert {
    condition     = aws_instance.web-server.instance_type == "t3.micro"
    error_message = "Default instance type should be t3.micro"
  }
}

run "valid_custom_network" {
  command = plan

  variables {
    vpc-cidr    = "10.1.0.0/16"
    subnet-cidr = "10.1.5.0/24"
  }

  assert {
    condition     = aws_vpc.web-vpc.cidr_block == "10.1.0.0/16"
    error_message = "VPC should use the custom CIDR"
  }
}

run "myIP_missing_prefix" {
  command = plan
  variables {
    myIP = "203.0.113.5"
  }
  expect_failures = [var.myIP]
}

run "myIP_not_an_ip" {
  command = plan
  variables {
    myIP = "my-laptop"
  }
  expect_failures = [var.myIP]
}

run "myIP_open_to_the_world" {
  command = plan
  variables {
    myIP = "0.0.0.0/0"
  }
  expect_failures = [var.myIP]
}

run "vpc_cidr_invalid" {
  command = plan
  variables {
    vpc-cidr = "10.0.0.0"
  }
  expect_failures = [var.vpc-cidr]
}

run "subnet_cidr_invalid" {
  command = plan
  variables {
    subnet-cidr = "not-a-cidr"
  }
  expect_failures = [var.subnet-cidr]
}

run "subnet_outside_vpc" {
  command = plan
  variables {
    subnet-cidr = "192.168.0.0/24"
  }
  expect_failures = [var.subnet-cidr]
}

run "subnet_larger_than_vpc" {
  command = plan
  variables {
    subnet-cidr = "10.0.0.0/8"
  }
  expect_failures = [var.subnet-cidr]
}

run "az_invalid" {
  command = plan
  variables {
    az = "east"
  }
  expect_failures = [var.az]
}

run "instance_type_invalid" {
  command = plan
  variables {
    instance_type = "big"
  }
  expect_failures = [var.instance_type]
}
