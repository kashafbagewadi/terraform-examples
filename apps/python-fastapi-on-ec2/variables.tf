variable "vpc-cidr" {
  type        = string
  default     = "10.0.0.0/16"
  description = "CIDR block for the VPC"

  validation {
    condition     = can(cidrnetmask(var.vpc-cidr))
    error_message = "vpc-cidr must be a valid IPv4 CIDR block, for example 10.0.0.0/16."
  }
}

variable "subnet-cidr" {
  type        = string
  default     = "10.0.0.0/24"
  description = "CIDR block for the public subnet (must be inside vpc-cidr)"

  validation {
    condition     = can(cidrnetmask(var.subnet-cidr))
    error_message = "subnet-cidr must be a valid IPv4 CIDR block, for example 10.0.0.0/24."
  }

  validation {
    condition     = !can(cidrnetmask(var.subnet-cidr)) || !can(cidrnetmask(var.vpc-cidr)) || (tonumber(split("/", var.subnet-cidr)[1]) >= tonumber(split("/", var.vpc-cidr)[1]) && cidrhost("${cidrhost(var.subnet-cidr, 0)}/${split("/", var.vpc-cidr)[1]}", 0) == cidrhost(var.vpc-cidr, 0))
    error_message = "subnet-cidr must be a range inside vpc-cidr."
  }
}

variable "az" {
  type        = string
  default     = "us-east-1a"
  description = "Availability zone for the public subnet"

  validation {
    condition     = can(regex("^[a-z]{2}-[a-z]+-[0-9][a-z]$", var.az))
    error_message = "az must look like an availability zone name, for example us-east-1a."
  }
}

variable "myIP" {
  type        = string
  description = "Your public IP in CIDR notation (for example 203.0.113.5/32). Only this range can SSH to the instance"

  validation {
    condition     = can(cidrnetmask(var.myIP))
    error_message = "myIP must be a valid IPv4 CIDR, for example 203.0.113.5/32 (do not forget the /32)."
  }

  validation {
    condition     = var.myIP != "0.0.0.0/0"
    error_message = "myIP must not be 0.0.0.0/0, which would open SSH to the whole internet."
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
