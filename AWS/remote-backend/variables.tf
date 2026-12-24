variable "region" {
  type        = string
  default     = "us-east-1"
  description = "AWS region for the state bucket and lock table"
}

variable "env" {
  type        = string
  default     = "dev"
  description = "Environment name used in resource names"
}
