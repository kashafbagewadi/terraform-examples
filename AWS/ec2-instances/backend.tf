# Remote backend for the root configuration.
# Backend blocks cannot use variables or interpolation, so values are hardcoded.
# The bucket and lock table are created by ../remote-backend (apply that first).
# Replace ACCOUNT_ID with your AWS account ID (see `terraform output bucket_name`
# in ../remote-backend).
terraform {
  backend "s3" {
    bucket         = "terraform-state-ACCOUNT_ID-dev"
    key            = "ec2-instances/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
    dynamodb_table = "terraform-state-lock-table-dev"
  }
}
