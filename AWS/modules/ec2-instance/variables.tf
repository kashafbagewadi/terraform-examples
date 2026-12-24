variable "ami" {
  type        = string
  description = "AMI ID for the instance (region-specific)"

  validation {
    condition     = can(regex("^ami-[0-9a-f]{8,17}$", var.ami))
    error_message = "ami must look like an AMI ID, for example ami-0123456789abcdef0."
  }
}

variable "instance_type" {
  type        = string
  description = "EC2 instance type, for example t3.micro"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]*[0-9][a-z0-9-]*\\.[a-z0-9]+$", var.instance_type))
    error_message = "instance_type must look like an EC2 instance type, for example t3.micro."
  }
}

variable "name" {
  type        = string
  description = "Value of the Name tag"

  validation {
    condition     = length(var.name) > 0 && length(var.name) <= 255
    error_message = "name must be between 1 and 255 characters."
  }
}

variable "env" {
  type        = string
  description = "Value of the Environment tag"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]*$", var.env))
    error_message = "env must contain only lowercase letters, numbers and hyphens, for example dev or prod."
  }
}
