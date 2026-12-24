variable "ami" {
  type        = string
  description = "Variable for EC2 AMI"
}

variable "instance_type" {
  type        = string
  description = "Variable for EC2 instance_type"
}

variable "name" {
  type        = string
  description = "Variable for EC2 instance name"
}

variable "env" {
  type        = string
  description = "Variable for environment"
}