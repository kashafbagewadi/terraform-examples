# Tests for the VPC module: resource layout, NAT modes and input validation.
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
  name                 = "demo"
  vpc_cidr             = "10.0.0.0/16"
  public_subnet_cidrs  = ["10.0.0.0/24", "10.0.1.0/24"]
  private_subnet_cidrs = ["10.0.10.0/24", "10.0.11.0/24"]
}

# ---------------------------------------------------------------- layout

run "defaults_create_subnets_in_first_azs" {
  command = plan

  assert {
    condition     = toset(keys(aws_subnet.public)) == toset(["us-east-1a", "us-east-1b"])
    error_message = "Public subnet i should be placed in AZ i"
  }

  assert {
    condition     = toset(keys(aws_subnet.private)) == toset(["us-east-1a", "us-east-1b"])
    error_message = "Private subnet i should be placed in AZ i"
  }

  assert {
    condition     = aws_subnet.public["us-east-1a"].map_public_ip_on_launch == true
    error_message = "Public subnets should auto-assign public IPs"
  }
}

run "tags_and_names" {
  command = plan
  variables {
    tags = { Project = "demo-project" }
  }

  assert {
    condition     = aws_vpc.this.tags["Name"] == "demo" && aws_vpc.this.tags["Project"] == "demo-project"
    error_message = "VPC should have the Name tag and the caller's tags"
  }

  assert {
    condition     = aws_subnet.public["us-east-1a"].tags["Name"] == "demo-public-us-east-1a" && aws_subnet.public["us-east-1a"].tags["Tier"] == "public"
    error_message = "Public subnets need Name and Tier=public tags"
  }

  assert {
    condition     = aws_subnet.private["us-east-1b"].tags["Name"] == "demo-private-us-east-1b" && aws_subnet.private["us-east-1b"].tags["Tier"] == "private"
    error_message = "Private subnets need Name and Tier=private tags"
  }

  assert {
    condition     = aws_internet_gateway.this.tags["Project"] == "demo-project" && aws_route_table.public.tags["Project"] == "demo-project"
    error_message = "Caller tags should reach the IGW and route tables"
  }
}

run "subnet_tags_apply_to_their_own_tier_only" {
  command = plan
  variables {
    public_subnet_tags  = { "kubernetes.io/role/elb" = "1" }
    private_subnet_tags = { "kubernetes.io/role/internal-elb" = "1" }
  }

  assert {
    condition = (
      aws_subnet.public["us-east-1a"].tags["kubernetes.io/role/elb"] == "1" &&
      aws_subnet.public["us-east-1b"].tags["kubernetes.io/role/elb"] == "1" &&
      !contains(keys(aws_subnet.public["us-east-1a"].tags), "kubernetes.io/role/internal-elb")
    )
    error_message = "public_subnet_tags should reach every public subnet and no private one"
  }

  assert {
    condition = (
      aws_subnet.private["us-east-1a"].tags["kubernetes.io/role/internal-elb"] == "1" &&
      aws_subnet.private["us-east-1b"].tags["kubernetes.io/role/internal-elb"] == "1" &&
      !contains(keys(aws_subnet.private["us-east-1a"].tags), "kubernetes.io/role/elb")
    )
    error_message = "private_subnet_tags should reach every private subnet and no public one"
  }

  assert {
    condition     = !contains(keys(aws_vpc.this.tags), "kubernetes.io/role/elb") && !contains(keys(aws_route_table.public.tags), "kubernetes.io/role/elb")
    error_message = "Subnet tags should not leak onto the VPC or route tables"
  }
}

run "subnet_tags_override_common_tags_but_not_name_or_tier" {
  command = plan
  variables {
    tags                = { Team = "platform", Tier = "from-tags" }
    public_subnet_tags  = { Team = "web", Name = "hijacked" }
    private_subnet_tags = { Tier = "hijacked" }
  }

  assert {
    condition     = aws_subnet.public["us-east-1a"].tags["Team"] == "web" && aws_subnet.private["us-east-1a"].tags["Team"] == "platform"
    error_message = "A subnet tag should win over the same key in tags, only for its own tier"
  }

  assert {
    condition     = aws_subnet.public["us-east-1a"].tags["Name"] == "demo-public-us-east-1a" && aws_subnet.public["us-east-1a"].tags["Tier"] == "public"
    error_message = "The module's Name and Tier tags on public subnets must not be overridable"
  }

  assert {
    condition     = aws_subnet.private["us-east-1a"].tags["Name"] == "demo-private-us-east-1a" && aws_subnet.private["us-east-1a"].tags["Tier"] == "private"
    error_message = "The module's Name and Tier tags on private subnets must not be overridable"
  }
}

run "dns_enabled" {
  command = plan

  assert {
    condition     = aws_vpc.this.enable_dns_support == true && aws_vpc.this.enable_dns_hostnames == true
    error_message = "DNS support and hostnames should be enabled"
  }
}

run "explicit_azs_are_used" {
  command = plan
  variables {
    azs = ["us-east-1c", "us-east-1d"]
  }

  assert {
    condition     = toset(keys(aws_subnet.public)) == toset(["us-east-1c", "us-east-1d"])
    error_message = "Subnets should use the AZs given in var.azs"
  }
}

run "private_subnets_only" {
  command = plan
  variables {
    public_subnet_cidrs = []
    nat_gateway_mode    = "none"
  }

  assert {
    condition     = length(aws_subnet.public) == 0 && length(aws_subnet.private) == 2
    error_message = "A VPC with only private subnets should be allowed when NAT is off"
  }
}

# ------------------------------------------------------------- NAT modes

run "nat_single_creates_one_nat_and_routes_every_private_subnet_to_it" {
  command = plan
  variables {
    nat_gateway_mode = "single"
  }

  assert {
    condition     = toset(keys(aws_nat_gateway.this)) == toset(["us-east-1a"]) && toset(keys(aws_eip.nat)) == toset(["us-east-1a"])
    error_message = "single mode should create exactly one NAT Gateway and EIP, in the first public AZ"
  }

  assert {
    condition     = length(aws_route.private) == 2
    error_message = "Every private route table needs a default route to the NAT"
  }
}

run "nat_per_az_creates_one_nat_per_public_subnet" {
  command = plan
  variables {
    nat_gateway_mode = "per_az"
  }

  assert {
    condition     = toset(keys(aws_nat_gateway.this)) == toset(["us-east-1a", "us-east-1b"]) && length(aws_eip.nat) == 2
    error_message = "per_az mode should create a NAT Gateway and EIP in every public subnet's AZ"
  }

  assert {
    condition     = length(aws_route.private) == 2
    error_message = "Every private route table needs a default route to a NAT"
  }
}

run "nat_none_creates_no_nat_and_no_private_routes" {
  command = plan
  variables {
    nat_gateway_mode = "none"
  }

  assert {
    condition     = length(aws_nat_gateway.this) == 0 && length(aws_eip.nat) == 0 && length(aws_route.private) == 0
    error_message = "none mode should create no NAT Gateways, EIPs or private default routes"
  }
}

run "private_route_tables_exist_per_az_and_public_route_goes_to_igw" {
  command = plan

  assert {
    condition     = toset(keys(aws_route_table.private)) == toset(["us-east-1a", "us-east-1b"])
    error_message = "There should be one private route table per private subnet"
  }

  assert {
    condition     = aws_route.public.destination_cidr_block == "0.0.0.0/0"
    error_message = "The public route table should have a default route"
  }
}

# ------------------------------------------- S3 and DynamoDB gateway endpoints

run "gateway_endpoints_are_created_by_default" {
  command = plan

  assert {
    condition     = toset(keys(aws_vpc_endpoint.gateway)) == toset(["s3", "dynamodb"])
    error_message = "S3 and DynamoDB gateway endpoints should both be created by default"
  }

  assert {
    condition     = aws_vpc_endpoint.gateway["s3"].service_name == "com.amazonaws.us-east-1.s3" && aws_vpc_endpoint.gateway["dynamodb"].service_name == "com.amazonaws.us-east-1.dynamodb"
    error_message = "Endpoints should point at the regional S3 and DynamoDB services"
  }

  assert {
    condition     = aws_vpc_endpoint.gateway["s3"].vpc_endpoint_type == "Gateway" && aws_vpc_endpoint.gateway["dynamodb"].vpc_endpoint_type == "Gateway"
    error_message = "Both endpoints should be Gateway endpoints"
  }

  assert {
    condition     = aws_vpc_endpoint.gateway["s3"].tags["Name"] == "demo-s3" && aws_vpc_endpoint.gateway["dynamodb"].tags["Name"] == "demo-dynamodb"
    error_message = "Endpoints should have Name tags"
  }
}

run "gateway_endpoints_are_attached_to_every_private_route_table" {
  command = plan

  assert {
    condition = toset(keys(aws_vpc_endpoint_route_table_association.gateway_private)) == toset([
      "s3/us-east-1a", "s3/us-east-1b", "dynamodb/us-east-1a", "dynamodb/us-east-1b"
    ])
    error_message = "Each endpoint should be associated with each private route table"
  }
}

run "dynamodb_endpoint_can_be_disabled" {
  command = plan
  variables {
    enable_dynamodb_gateway_endpoint = false
  }

  assert {
    condition     = toset(keys(aws_vpc_endpoint.gateway)) == toset(["s3"]) && length(aws_vpc_endpoint_route_table_association.gateway_private) == 2
    error_message = "Only the S3 endpoint and its two associations should remain"
  }
}

run "s3_endpoint_can_be_disabled" {
  command = plan
  variables {
    enable_s3_gateway_endpoint = false
  }

  assert {
    condition     = toset(keys(aws_vpc_endpoint.gateway)) == toset(["dynamodb"]) && length(aws_vpc_endpoint_route_table_association.gateway_private) == 2
    error_message = "Only the DynamoDB endpoint and its two associations should remain"
  }
}

run "both_gateway_endpoints_can_be_disabled" {
  command = plan
  variables {
    enable_s3_gateway_endpoint       = false
    enable_dynamodb_gateway_endpoint = false
  }

  assert {
    condition     = length(aws_vpc_endpoint.gateway) == 0 && length(aws_vpc_endpoint_route_table_association.gateway_private) == 0
    error_message = "No endpoints or associations should be created when both are disabled"
  }
}

run "gateway_endpoints_not_created_without_private_subnets" {
  command = plan
  variables {
    private_subnet_cidrs = []
  }

  assert {
    condition     = length(aws_vpc_endpoint.gateway) == 0
    error_message = "Endpoints with no private route tables to attach to would be useless, so they should be skipped"
  }
}

run "gateway_endpoints_work_without_nat" {
  command = plan
  variables {
    nat_gateway_mode = "none"
  }

  assert {
    condition     = length(aws_nat_gateway.this) == 0 && length(aws_vpc_endpoint_route_table_association.gateway_private) == 4
    error_message = "Private subnets should keep S3 and DynamoDB access via the endpoints even with no NAT Gateway"
  }
}

# --------------------------------------------- variable validation: name

run "name_too_short" {
  command = plan
  variables {
    name = "a"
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
    name = "my_vpc"
  }
  expect_failures = [var.name]
}

run "name_too_long" {
  command = plan
  variables {
    name = join("", [for i in range(33) : "a"])
  }
  expect_failures = [var.name]
}

# ----------------------------------------- variable validation: vpc_cidr

run "vpc_cidr_invalid" {
  command = plan
  variables {
    vpc_cidr             = "10.0.0.0"
    public_subnet_cidrs  = []
    private_subnet_cidrs = []
  }
  expect_failures = [var.vpc_cidr]
}

run "vpc_cidr_too_large" {
  command = plan
  variables {
    vpc_cidr             = "10.0.0.0/8"
    public_subnet_cidrs  = []
    private_subnet_cidrs = []
  }
  expect_failures = [var.vpc_cidr]
}

run "vpc_cidr_too_small" {
  command = plan
  variables {
    vpc_cidr             = "10.0.0.0/29"
    public_subnet_cidrs  = []
    private_subnet_cidrs = []
  }
  expect_failures = [var.vpc_cidr]
}

# ------------------------------------- variable validation: nat and azs

run "nat_mode_invalid" {
  command = plan
  variables {
    nat_gateway_mode = "always"
  }
  expect_failures = [var.nat_gateway_mode]
}

run "azs_bad_format" {
  command = plan
  variables {
    azs = ["east-1"]
  }
  expect_failures = [var.azs]
}

run "azs_duplicates" {
  command = plan
  variables {
    azs = ["us-east-1a", "us-east-1a"]
  }
  expect_failures = [var.azs]
}

# ------------------------------------ variable validation: subnet CIDRs

run "public_cidr_invalid" {
  command = plan
  variables {
    public_subnet_cidrs = ["not-a-cidr"]
  }
  expect_failures = [var.public_subnet_cidrs]
}

run "public_cidr_outside_vpc" {
  command = plan
  variables {
    public_subnet_cidrs = ["192.168.0.0/24"]
  }
  expect_failures = [var.public_subnet_cidrs]
}

run "public_cidr_larger_than_vpc" {
  command = plan
  variables {
    public_subnet_cidrs = ["10.0.0.0/15"]
  }
  expect_failures = [var.public_subnet_cidrs]
}

run "public_cidr_too_small_for_aws" {
  command = plan
  variables {
    public_subnet_cidrs = ["10.0.0.0/29"]
  }
  expect_failures = [var.public_subnet_cidrs]
}

run "private_cidr_invalid" {
  command = plan
  variables {
    private_subnet_cidrs = ["10.0.10.0"]
  }
  expect_failures = [var.private_subnet_cidrs]
}

run "private_cidr_outside_vpc" {
  command = plan
  variables {
    private_subnet_cidrs = ["172.16.0.0/24"]
  }
  expect_failures = [var.private_subnet_cidrs]
}

run "private_cidr_too_small_for_aws" {
  command = plan
  variables {
    private_subnet_cidrs = ["10.0.10.0/29"]
  }
  expect_failures = [var.private_subnet_cidrs]
}

# ------------------------------- preconditions on aws_vpc.this (cross-input)

run "overlap_exact_duplicate_within_public" {
  command = plan
  variables {
    public_subnet_cidrs = ["10.0.0.0/24", "10.0.0.0/24"]
  }
  expect_failures = [aws_vpc.this]
}

run "overlap_between_public_and_private" {
  command = plan
  variables {
    private_subnet_cidrs = ["10.0.0.0/24", "10.0.11.0/24"]
  }
  expect_failures = [aws_vpc.this]
}

run "overlap_nested_blocks_within_private" {
  command = plan
  variables {
    private_subnet_cidrs = ["10.0.10.0/24", "10.0.10.128/25"]
  }
  expect_failures = [aws_vpc.this]
}

run "adjacent_blocks_do_not_overlap" {
  command = plan
  variables {
    public_subnet_cidrs  = ["10.0.0.0/25", "10.0.0.128/25"]
    private_subnet_cidrs = ["10.0.1.0/24"]
  }

  assert {
    condition     = length(aws_subnet.public) == 2
    error_message = "Adjacent, non-overlapping blocks should be accepted"
  }
}

run "more_subnets_than_azs" {
  command = plan
  variables {
    public_subnet_cidrs = ["10.0.0.0/24", "10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
  }
  expect_failures = [aws_vpc.this]
}

run "nat_single_without_public_subnets" {
  command = plan
  variables {
    public_subnet_cidrs = []
    nat_gateway_mode    = "single"
  }
  expect_failures = [aws_vpc.this]
}

run "nat_per_az_without_public_subnet_in_a_private_az" {
  command = plan
  variables {
    public_subnet_cidrs = ["10.0.0.0/24"]
    nat_gateway_mode    = "per_az"
  }
  expect_failures = [aws_vpc.this]
}
