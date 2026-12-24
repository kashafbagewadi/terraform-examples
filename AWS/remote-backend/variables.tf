variable "region" {
  type        = string
  default     = "us-east-1"
  description = "AWS region for the state bucket and lock table"

  validation {
    condition     = can(regex("^[a-z]{2}(-[a-z]+)+-[0-9]$", var.region))
    error_message = "region must look like an AWS region name, for example us-east-1."
  }
}

variable "env" {
  type        = string
  default     = "dev"
  description = "Environment name used in resource names"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{0,19}$", var.env))
    error_message = "env must be 1-20 characters: lowercase letters, numbers and hyphens, starting with a letter or number (it becomes part of the S3 bucket name)."
  }
}
