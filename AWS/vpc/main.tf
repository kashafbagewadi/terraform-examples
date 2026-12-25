provider "aws" {
  region = var.region
}

module "vpc" {
  source                           = "../modules/vpc"
  name                             = var.name
  azs                              = var.azs
  vpc_cidr                         = var.vpc_cidr
  public_subnet_cidrs              = var.public_subnet_cidrs
  private_subnet_cidrs             = var.private_subnet_cidrs
  nat_gateway_mode                 = var.nat_gateway_mode
  enable_s3_gateway_endpoint       = var.enable_s3_gateway_endpoint
  enable_dynamodb_gateway_endpoint = var.enable_dynamodb_gateway_endpoint
  public_subnet_tags               = var.public_subnet_tags
  private_subnet_tags              = var.private_subnet_tags
  tags                             = var.tags
}
