provider "aws" {
  region = var.region
}

data "aws_caller_identity" "current" {}

locals {
  bucket_name = "${var.name}-artifacts-${data.aws_caller_identity.current.account_id}"
}
