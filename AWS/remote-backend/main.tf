# Bootstrap configuration: creates the S3 bucket and DynamoDB table used as the
# remote backend by the root configuration in ../ .
# Run this ONCE with local state, before `terraform init` in ../ .

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
  required_version = ">= 1.15"
}

provider "aws" {
  region = var.region
}

data "aws_caller_identity" "current" {}

locals {
  # Account ID makes the globally-unique S3 bucket name deterministic
  bucket_name = "terraform-state-${data.aws_caller_identity.current.account_id}-${var.env}"
  table_name  = "terraform-state-lock-table-${var.env}"
}

### Remote backend - S3 bucket
resource "aws_s3_bucket" "tf-state-bucket" {
  bucket = local.bucket_name

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_versioning" "tf-state-bucket" {
  bucket = aws_s3_bucket.tf-state-bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "tf-state-bucket" {
  bucket = aws_s3_bucket.tf-state-bucket.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "tf-state-bucket" {
  bucket                  = aws_s3_bucket.tf-state-bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

### Remote backend - DynamoDB lock table
resource "aws_dynamodb_table" "tf-state-lock-table" {
  name         = local.table_name
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "LockID"

  attribute {
    name = "LockID"
    type = "S"
  }
}
