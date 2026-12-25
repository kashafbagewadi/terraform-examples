variable "region" {
  type        = string
  description = "The name of AWS Region where resources will be created, for example us-east-1."
  nullable    = false

  validation {
    condition     = can(regex("^[a-z]{2}(-[a-z]+)+-[0-9]$", var.region))
    error_message = "region must look like an AWS region name, for example us-east-1 or eu-central-1 (not an Availability Zone such as us-east-1a)."
  }
}

variable "name" {
  type        = string
  description = "The name for all resources between 2-32 characters long: letters, digits and hyphens allowed."
}

variable "vpc_cidr" {
  type        = string
  description = "IPv4 CIDR notation of the VPC between /16 and /28."
  nullable    = false
}

variable "azs" {
  type        = list(string)
  description = "Availability Zone names. Leave empty to use the available AZs of the current region (alphabetical order). Subnet i is placed in AZ i."
  default     = []
  nullable    = false
}

variable "public_subnet_cidrs" {
  type        = list(string)
  description = "IPv4 CIDRs of the public subnets, one per AZ, in AZ order. Each must be inside vpc_cidr and between /16 and /28."
  nullable    = false
}

variable "private_subnet_cidrs" {
  type        = list(string)
  description = "IPv4 CIDRs of the private subnets, one per AZ, in AZ order. Each must be inside vpc_cidr and between /16 and /28."
  nullable    = false
}

variable "nat_gateway_mode" {
  type        = string
  description = "NAT Gateway layout for the private subnets: \"none\" (no internet access), \"single\" (one NAT, cheapest) or \"per_az\" (one NAT per public subnet, highest availability)."
  default     = "single"
}

variable "enable_s3_gateway_endpoint" {
  type        = bool
  description = "Enable/disable S3 Gateway Endpoint for VPC."
  default     = true
  nullable    = false
}

variable "enable_dynamodb_gateway_endpoint" {
  type        = bool
  description = "Enable/disable DynamoDB Gateway Endpoint for VPC."
  default     = true
  nullable    = false
}

variable "tags" {
  description = "Tags to every taggable resource like Name and Tier (public/private tag on subnets)."
  type        = map(string)
  default     = {}
  nullable    = false
}

variable "public_subnet_tags" {
  description = "Extra tags for the public subnets only, merged over tags. Name and Tier are set by the module and cannot be overridden."
  type        = map(string)
  default     = {}
  nullable    = false
}

variable "private_subnet_tags" {
  description = "Extra tags for the private subnets only, merged over tags. Name and Tier are set by the module and cannot be overridden."
  type        = map(string)
  default     = {}
  nullable    = false
}
