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
  default     = "web-app"
  nullable    = false
  description = "The name for AWS resources between 3-30 characters."
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,28}[a-z0-9]$", var.name))
    error_message = "The name should be between 3-30 character long and must start with lowercase letter, then it could be lowercase letters, digits and hyphens. It shouldn't end with '-'."
  }
}

variable "github_owner" {
  type        = string
  nullable    = false
  description = "The username of GitHub Owner upto 39 characters."
  validation {
    condition     = can(regex("^[A-Za-z0-9]([A-Za-z0-9]|-[A-Za-z0-9]){0,38}$", var.github_owner))
    error_message = "The GitHub Owner allows up to 39 characters and no double or edge hyphens."
  }
}

variable "github_repo" {
  type        = string
  nullable    = false
  description = "The name of GitHub repository."
  validation {
    condition     = can(regex("^[A-Za-z0-9._-]{1,100}$", var.github_repo)) && !contains([".", ".."], var.github_repo)
    error_message = "The repository name allows up to 100 letters, digits, dots, underscores and hyphens, and can't be '.' or '..'."
  }
}

variable "github_branch" {
  type        = string
  default     = "main"
  nullable    = false
  description = "The name of GitHub branch."
  validation {
    condition     = can(regex("^[A-Za-z0-9._/-]+$", var.github_branch)) && !startswith(var.github_branch, "/") && !endswith(var.github_branch, "/")
    error_message = "The GitHub branch must not start or end with '/'."
  }
}

variable "node_major_version" {
  type        = string
  default     = "24"
  nullable    = false
  description = "The major version of Node.JS."
  validation {
    condition     = can(regex("^[0-9]{2}$", var.node_major_version))
    error_message = "It should be a 2-digit number without '.'"
  }
}

variable "instance_type" {
  type        = string
  default     = "t3.micro"
  nullable    = false
  description = "The EC2 instance_type for Elastic Beanstalk environment."
  validation {
    condition     = can(regex("^[a-z][a-z0-9]*[.][a-z0-9]+$", var.instance_type))
    error_message = "It should be a valid EC2 instance_type."
  }
}

variable "artifact_retention_days" {
  type        = number
  default     = 30
  nullable    = false
  description = "The retention period for Amazon S3 artifact."
  validation {
    condition     = var.artifact_retention_days >= 1 && var.artifact_retention_days == floor(var.artifact_retention_days)
    error_message = "It should be a whole number, at least 1."
  }
}

variable "tags" {
  type        = map(string)
  default     = {}
  nullable    = false
  description = "Tags for AWS Resources."
}
