variable "name" {
  type        = string
  description = "The name for all resources between 2-32 characters long: letters, digits and hyphens allowed."
  validation {
    condition     = can(regex("^[A-Za-z0-9][A-Za-z0-9-]{0,30}[A-Za-z0-9]$", var.name))
    error_message = "The name should be between 2-32 character long and must start and end with alphanumeric (it can't start/end with '-')"
  }
}

variable "vpc_cidr" {
  type        = string
  description = "IPv4 CIDR notation of the VPC between /16 and /28."
  nullable    = false
  validation {
    condition     = can(cidrnetmask(var.vpc_cidr))
    error_message = "vpc_cidr must be a valid IPv4 CIDR, for example 10.0.0.0/16"
  }
  validation {
    condition     = !can(cidrnetmask(var.vpc_cidr)) || (tonumber(split("/", var.vpc_cidr)[1]) >= 16 && tonumber(split("/", var.vpc_cidr)[1]) <= 28)
    error_message = "The VPC CIDR range must between /16 and /28"
  }
}

variable "azs" {
  type        = list(string)
  description = "Availability Zone names. Leave empty to use the available AZs of the current region (alphabetical order). Subnet i is placed in AZ i."
  default     = []
  nullable    = false

  validation {
    condition     = alltrue([for az in var.azs : can(regex("^[a-z]{2}(-[a-z]+)+-[0-9][a-z]$", az))])
    error_message = "Each AZ must look like an availability zone name, for example us-east-1a."
  }

  validation {
    condition     = length(distinct(var.azs)) == length(var.azs)
    error_message = "azs must not contain duplicates."
  }
}

variable "public_subnet_cidrs" {
  type        = list(string)
  description = "IPv4 CIDRs of the public subnets, one per AZ, in AZ order. Each must be inside vpc_cidr and between /16 and /28."
  nullable    = false

  validation {
    condition     = alltrue([for c in var.public_subnet_cidrs : can(cidrnetmask(c))])
    error_message = "Every public subnet CIDR must be a valid IPv4 CIDR, for example 10.0.0.0/24."
  }

  validation {
    condition = alltrue([
      for c in var.public_subnet_cidrs :
      can(cidrnetmask(c)) ? (tonumber(split("/", c)[1]) >= 16 && tonumber(split("/", c)[1]) <= 28) : true
    ])
    error_message = "Every public subnet CIDR must be between /16 and /28 (the sizes AWS allows)."
  }

  validation {
    condition = alltrue([
      for c in var.public_subnet_cidrs :
      (can(cidrnetmask(c)) && can(cidrnetmask(var.vpc_cidr))) ? (
        tonumber(split("/", c)[1]) >= tonumber(split("/", var.vpc_cidr)[1]) &&
        cidrhost("${cidrhost(c, 0)}/${split("/", var.vpc_cidr)[1]}", 0) == cidrhost(var.vpc_cidr, 0)
      ) : true
    ])
    error_message = "Every public subnet CIDR must be inside vpc_cidr."
  }
}

variable "private_subnet_cidrs" {
  type        = list(string)
  description = "IPv4 CIDRs of the private subnets, one per AZ, in AZ order. Each must be inside vpc_cidr and between /16 and /28."
  nullable    = false

  validation {
    condition     = alltrue([for c in var.private_subnet_cidrs : can(cidrnetmask(c))])
    error_message = "Every private subnet CIDR must be a valid IPv4 CIDR, for example 10.0.10.0/24."
  }

  validation {
    condition = alltrue([
      for c in var.private_subnet_cidrs :
      can(cidrnetmask(c)) ? (tonumber(split("/", c)[1]) >= 16 && tonumber(split("/", c)[1]) <= 28) : true
    ])
    error_message = "Every private subnet CIDR must be between /16 and /28 (the sizes AWS allows)."
  }

  validation {
    condition = alltrue([
      for c in var.private_subnet_cidrs :
      (can(cidrnetmask(c)) && can(cidrnetmask(var.vpc_cidr))) ? (
        tonumber(split("/", c)[1]) >= tonumber(split("/", var.vpc_cidr)[1]) &&
        cidrhost("${cidrhost(c, 0)}/${split("/", var.vpc_cidr)[1]}", 0) == cidrhost(var.vpc_cidr, 0)
      ) : true
    ])
    error_message = "Every private subnet CIDR must be inside vpc_cidr."
  }
}

variable "nat_gateway_mode" {
  type        = string
  description = "NAT Gateway layout for the private subnets: \"none\" (no internet access), \"single\" (one NAT, cheapest) or \"per_az\" (one NAT per public subnet, highest availability)."
  default     = "single"
  validation {
    condition     = contains(["none", "single", "per_az"], var.nat_gateway_mode)
    error_message = "nat_gateway_mode must be \"none\", \"single\" or \"per_az\"."
  }
}

variable "enable_s3_gateway_endpoint" {
  type        = bool
  description = "Create a free S3 gateway endpoint and add it to the private route tables, so private subnets reach S3 without a NAT Gateway. Ignored when there are no private subnets."
  default     = true
  nullable    = false
}

variable "enable_dynamodb_gateway_endpoint" {
  type        = bool
  description = "Create a free DynamoDB gateway endpoint and add it to the private route tables, so private subnets reach DynamoDB without a NAT Gateway. Ignored when there are no private subnets."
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
