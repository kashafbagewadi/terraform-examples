variable "region" {
  type        = string
  default     = "us-east-1"
  description = "AWS region to deploy into"

  validation {
    condition     = can(regex("^[a-z]{2}(-[a-z]+)+-[0-9]$", var.region))
    error_message = "region must look like an AWS region name, for example us-east-1."
  }
}

variable "instance_names" {
  type        = set(string)
  default     = ["one", "two", "three"]
  description = "One EC2 instance is created per entry, named webserver-<entry>"

  validation {
    condition     = length(var.instance_names) > 0
    error_message = "instance_names must contain at least one entry."
  }

  validation {
    condition     = alltrue([for n in var.instance_names : can(regex("^[a-z0-9][a-z0-9-]*$", n))])
    error_message = "Each instance name must contain only lowercase letters, numbers and hyphens."
  }
}

variable "ami" {
  type        = string
  default     = "ami-03bb220679d2049ac"
  description = "AMI ID for the instances. AMI IDs are region-specific, so change it if you change region"

  validation {
    condition     = can(regex("^ami-[0-9a-f]{8,17}$", var.ami))
    error_message = "ami must look like an AMI ID, for example ami-0123456789abcdef0."
  }
}

variable "instance_type" {
  type        = string
  default     = "t3.micro"
  description = "EC2 instance type"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]*[0-9][a-z0-9-]*\\.[a-z0-9]+$", var.instance_type))
    error_message = "instance_type must look like an EC2 instance type, for example t3.micro."
  }
}

variable "env" {
  type        = string
  default     = "dev"
  description = "Environment name, used for the Environment tag"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]*$", var.env))
    error_message = "env must contain only lowercase letters, numbers and hyphens, for example dev or prod."
  }
}
