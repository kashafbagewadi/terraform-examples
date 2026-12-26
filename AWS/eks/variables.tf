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
  validation {
    condition     = can(regex("^[A-Za-z0-9][A-Za-z0-9-]{0,30}[A-Za-z0-9]$", var.name))
    error_message = "The name should be between 2-32 character long and must start and end with alphanumeric (it can't start/end with '-')"
  }
}

variable "kubernetes_version" {
  type        = string
  description = "Kubernetes version with 1.NN format, for example 1.36"
  nullable    = false
  validation {
    condition     = can(regex("^1[.][0-9]{2}$", var.kubernetes_version))
    error_message = "Kubernetes version must be in 1.NN format, for example 1.37"
  }
}

variable "vpc_cidr" {
  type        = string
  default     = "10.0.0.0/16"
  description = "IPv4 CIDR notation of the VPC between /16 and /28."
  nullable    = false
}

variable "public_subnet_cidrs" {
  type        = list(string)
  description = "IPv4 CIDRs of the public subnets, at least 2 entries required. Each must be inside vpc_cidr of /24."
  nullable    = false
  default     = ["10.0.0.0/24", "10.0.1.0/24"]
  validation {
    condition     = length(var.public_subnet_cidrs) >= 2
    error_message = "At least 2 subnet masks are required."
  }

  validation {
    condition     = alltrue([for c in var.public_subnet_cidrs : can(cidrnetmask(c))])
    error_message = "Every public subnet CIDR must be a valid IPv4 CIDR, for example 10.0.0.0/24."
  }

  validation {
    condition = alltrue([
      for c in var.public_subnet_cidrs :
      can(cidrnetmask(c)) ? (tonumber(split("/", c)[1]) == 24) : true
    ])
    error_message = "Every public subnet CIDR must be of /24 size."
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
  description = "IPv4 CIDRs of the private subnets, at least 2 entries required. Each must be inside vpc_cidr of /24."
  default     = ["10.0.10.0/24", "10.0.11.0/24"]
  nullable    = false
  validation {
    condition     = length(var.private_subnet_cidrs) >= 2
    error_message = "At least 2 subnet masks are required."
  }

  validation {
    condition     = alltrue([for c in var.private_subnet_cidrs : can(cidrnetmask(c))])
    error_message = "Every private subnet CIDR must be a valid IPv4 CIDR, for example 10.0.10.0/24."
  }

  validation {
    condition = alltrue([
      for c in var.private_subnet_cidrs :
      can(cidrnetmask(c)) ? (tonumber(split("/", c)[1]) == 24) : true
    ])
    error_message = "Every private subnet CIDR must be of /24 size."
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

variable "public_access_cidrs" {
  type        = list(string)
  nullable    = false
  description = "A non-empty list of valid CIDRs for a public access."
  validation {
    condition     = length(var.public_access_cidrs) > 0
    error_message = "Public access CIDR is required."
  }

  validation {
    condition     = alltrue([for c in var.public_access_cidrs : can(cidrnetmask(c))])
    error_message = "The public access CIDR must be a valid IPv4 CIDR, for example 10.0.0.0/24."
  }

  validation {
    condition     = !contains(var.public_access_cidrs, "0.0.0.0/0")
    error_message = "Public access shouldn't open to internet. 0.0.0.0/0 is not allowed for security reason."
  }
}

variable "node_instance_types" {
  type        = list(string)
  description = "Instance type of worker nodes."
  nullable    = false
  default     = ["t3.medium"]
  validation {
    condition     = length(var.node_instance_types) > 0
    error_message = "Node instance type is required."
  }

}

variable "node_min_size" {
  type        = number
  nullable    = false
  description = "The minimum number of worker nodes."
  default     = 1
  validation {
    condition     = var.node_min_size >= 1
    error_message = "The minimum number of worker nodes should be greater than or equal to one."
  }
}

variable "node_desired_size" {
  type        = number
  nullable    = false
  description = "The desired number of worker nodes."
  default     = 2
  validation {
    condition     = var.node_desired_size >= var.node_min_size && var.node_desired_size <= var.node_max_size
    error_message = "Node sizes must satisfy min <= desired <= max."
  }
}

variable "node_max_size" {
  type        = number
  nullable    = false
  description = "The maximum number of worker nodes."
  default     = 3
  validation {
    condition     = var.node_max_size >= 1
    error_message = "The maximum number of worker nodes should be greater than or equal one."
  }
}

variable "enabled_cluster_log_types" {
  type        = list(string)
  default     = []
  description = "The cluster log types could be from: api, audit, authenticator, controllerManager, scheduler"
  validation {
    condition     = alltrue([for t in var.enabled_cluster_log_types : contains(["api", "audit", "authenticator", "controllerManager", "scheduler"], t)])
    error_message = "The cluster log types could be from: api, audit, authenticator, controllerManager, scheduler"
  }
}

variable "tags" {
  description = "Tags to every taggable resource like Name, Tier, Environment, etc."
  type        = map(string)
  default     = {}
  nullable    = false
}

