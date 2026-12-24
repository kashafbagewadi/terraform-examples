# Tests for the input validation rules in variables.tf.
# Run with: terraform test
# The AWS provider is mocked, so no AWS credentials or real resources are needed.

mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
    }
  }
}

run "valid_defaults" {
  command = plan

  assert {
    condition     = aws_s3_bucket.tf-state-bucket.bucket == "terraform-state-123456789012-dev"
    error_message = "Bucket name should be terraform-state-<account-id>-<env>"
  }

  assert {
    condition     = aws_dynamodb_table.tf-state-lock-table.name == "terraform-state-lock-table-dev"
    error_message = "Lock table name should be terraform-state-lock-table-<env>"
  }

  assert {
    condition     = aws_dynamodb_table.tf-state-lock-table.hash_key == "LockID"
    error_message = "Lock table hash key must be LockID for Terraform state locking"
  }
}

run "valid_custom_env" {
  command = plan
  variables {
    env = "prod-1"
  }

  assert {
    condition     = aws_s3_bucket.tf-state-bucket.bucket == "terraform-state-123456789012-prod-1"
    error_message = "Bucket name should include the custom env"
  }
}

run "env_uppercase" {
  command = plan
  variables {
    env = "Prod"
  }
  expect_failures = [var.env]
}

run "env_empty" {
  command = plan
  variables {
    env = ""
  }
  expect_failures = [var.env]
}

run "env_too_long" {
  command = plan
  variables {
    env = "this-name-is-way-too-long-for-a-bucket"
  }
  expect_failures = [var.env]
}

run "region_invalid" {
  command = plan
  variables {
    region = "useast1"
  }
  expect_failures = [var.region]
}
