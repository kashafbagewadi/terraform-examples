# Tests for the EC2 module: tagging and input validation.
# Run with: terraform test
# The AWS provider is mocked, so no AWS credentials or real resources are needed.

mock_provider "aws" {}

variables {
  name          = "web-1"
  ami           = "ami-0123456789abcdef0"
  instance_type = "t3.micro"
  env           = "dev"
}

run "valid_inputs_set_tags_and_public_ip" {
  command = plan

  assert {
    condition     = aws_instance.web.tags["Name"] == "web-1"
    error_message = "Name tag should come from the name variable"
  }

  assert {
    condition     = aws_instance.web.tags["Environment"] == "dev"
    error_message = "Environment tag should come from the env variable"
  }

  assert {
    condition     = aws_instance.web.associate_public_ip_address == true
    error_message = "Instance should have a public IP address"
  }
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

run "name_empty" {
  command = plan
  variables {
    name = ""
  }
  expect_failures = [var.name]
}

run "name_too_long" {
  command = plan
  variables {
    name = join("", [for i in range(256) : "a"])
  }
  expect_failures = [var.name]
}

run "env_invalid" {
  command = plan
  variables {
    env = "Prod"
  }
  expect_failures = [var.env]
}
