#### Setting up S3 as a Remote Backend
terraform {
  backend "s3" {
    bucket = "terraform-state-bucket-${var.env}"
    key = "terraform.tfstate"
    region = "us-east-1"
    encrypt = true
    dynamodb_table = "terraform-state-lock-table-${var.env}"
  }
}