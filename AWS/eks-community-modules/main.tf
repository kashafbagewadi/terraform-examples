provider "aws" {
  region = var.region
}

data "aws_availability_zones" "available" {
  state = "available"
  lifecycle {
    postcondition {
      condition     = length(self.names) >= max(length(var.public_subnet_cidrs), length(var.private_subnet_cidrs))
      error_message = "This region has ${length(self.names)} available Availability Zones, but ${max(length(var.public_subnet_cidrs), length(var.private_subnet_cidrs))} are needed (one per subnet CIDR)."
    }
  }
}

module "vpc" {
  source              = "terraform-aws-modules/vpc/aws"
  version             = "6.9.0"
  name                = var.name
  cidr                = var.vpc_cidr
  azs                 = slice(data.aws_availability_zones.available.names, 0, max(length(var.public_subnet_cidrs), length(var.private_subnet_cidrs)))
  public_subnets      = var.public_subnet_cidrs
  private_subnets     = var.private_subnet_cidrs
  enable_nat_gateway  = true
  single_nat_gateway  = true
  public_subnet_tags  = { "kubernetes.io/role/elb" = "1" }
  private_subnet_tags = { "kubernetes.io/role/internal-elb" = "1" }
  tags                = var.tags
}
