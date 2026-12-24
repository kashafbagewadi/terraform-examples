variable "vpc-cidr" {
  type        = string
  default     = "10.0.0.0/16"
  description = "A variable for a VPC CIDR"
}

variable "subnet-cidr" {
  type        = string
  default     = "10.0.0.0/24"
  description = "A varibale for a Public Subnet CIDR"
}

variable "az" {
  type        = string
  default     = "us-east-1a"
  description = "A varibale for Availability Zone"
}

variable "myIP" {
  type = string
  # default = "203.0.113.5/32" # replace it with your IP address
  description = "A variable for my IP address notation"
}

# variable "ami" {
#       type = string
#       default = "ami-03bb220679d2049ac"
#       description = "Variable for EC2 AMI"
# }

variable "instance_type" {
  type        = string
  default     = "t3.micro"
  description = "Variable for EC2 instance_type"
}