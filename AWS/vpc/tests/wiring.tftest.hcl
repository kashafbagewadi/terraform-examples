# Tests that every variable of this example reaches the VPC module and that the
# outputs are wired through. Input validation and the cross-input checks live in
# the module, so they are tested there (AWS/modules/vpc/tests). Only the region
# check belongs to this example.
#
# Run with: terraform test
# The AWS provider is mocked, so no AWS credentials or real resources are needed.

mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["us-east-1a", "us-east-1b", "us-east-1c"]
    }
  }

  mock_data "aws_region" {
    defaults = {
      region = "us-east-1"
    }
  }
}

variables {
  region               = "us-east-1"
  name                 = "demo"
  vpc_cidr             = "10.0.0.0/16"
  public_subnet_cidrs  = ["10.0.0.0/24", "10.0.1.0/24"]
  private_subnet_cidrs = ["10.0.10.0/24", "10.0.11.0/24"]
}

# ---------------------------------------------------------------- outputs

run "defaults_create_one_subnet_per_cidr_and_expose_outputs" {
  command = plan

  assert {
    condition     = length(output.public_subnet_ids) == 2 && length(output.private_subnet_ids) == 2
    error_message = "One public and one private subnet should be created per CIDR"
  }

  assert {
    condition     = output.vpc_cidr_block == "10.0.0.0/16"
    error_message = "vpc_cidr should reach the module and come back as vpc_cidr_block"
  }

  assert {
    condition     = toset(output.azs) == toset(["us-east-1a", "us-east-1b", "us-east-1c"])
    error_message = "Without azs, the region's available AZs should be used"
  }
}

# ---------------------------------------------------------------- inputs reach the module

run "vpc_cidr_is_passed_to_the_module" {
  command = plan
  variables {
    vpc_cidr             = "172.16.0.0/16"
    public_subnet_cidrs  = ["172.16.0.0/24"]
    private_subnet_cidrs = ["172.16.10.0/24"]
  }

  assert {
    condition     = output.vpc_cidr_block == "172.16.0.0/16"
    error_message = "A custom vpc_cidr should be used"
  }
}

run "azs_are_passed_to_the_module" {
  command = plan
  variables {
    azs = ["us-east-1b", "us-east-1c"]
  }

  assert {
    condition     = toset(output.azs) == toset(["us-east-1b", "us-east-1c"])
    error_message = "azs should be passed to the module"
  }

  assert {
    condition     = toset(keys(module.vpc.private_route_table_ids)) == toset(["us-east-1b", "us-east-1c"])
    error_message = "Subnets should be placed in the AZs that were passed in"
  }
}

run "nat_gateway_mode_single_is_the_default" {
  command = plan

  assert {
    condition     = length(module.vpc.nat_gateway_ids) == 1
    error_message = "The default should create one NAT Gateway"
  }
}

run "nat_gateway_mode_none_is_passed_to_the_module" {
  command = plan
  variables {
    nat_gateway_mode = "none"
  }

  assert {
    condition     = length(module.vpc.nat_gateway_ids) == 0
    error_message = "nat_gateway_mode = none should create no NAT Gateway"
  }
}

run "nat_gateway_mode_per_az_is_passed_to_the_module" {
  command = plan
  variables {
    nat_gateway_mode = "per_az"
  }

  assert {
    condition     = length(module.vpc.nat_gateway_ids) == 2
    error_message = "nat_gateway_mode = per_az should create one NAT Gateway per public subnet"
  }
}

run "s3_endpoint_toggle_is_passed_to_the_module" {
  command = plan
  variables {
    enable_s3_gateway_endpoint = false
  }

  assert {
    condition     = module.vpc.s3_gateway_endpoint_id == null
    error_message = "enable_s3_gateway_endpoint = false should skip the S3 endpoint"
  }
}

run "dynamodb_endpoint_toggle_is_passed_to_the_module" {
  command = plan
  variables {
    enable_dynamodb_gateway_endpoint = false
  }

  assert {
    condition     = module.vpc.dynamodb_gateway_endpoint_id == null
    error_message = "enable_dynamodb_gateway_endpoint = false should skip the DynamoDB endpoint"
  }
}

# ---------------------------------------------------------------- validation

run "region_accepts_common_formats" {
  command = plan
  variables {
    region = "ap-southeast-2"
    azs    = ["ap-southeast-2a", "ap-southeast-2b"]
  }

  assert {
    condition     = length(output.public_subnet_ids) == 2
    error_message = "A valid region should be accepted"
  }
}

run "region_without_dashes" {
  command = plan
  variables {
    region = "useast1"
  }
  expect_failures = [var.region]
}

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

run "region_empty" {
  command = plan
  variables {
    region = ""
  }
  expect_failures = [var.region]
}
