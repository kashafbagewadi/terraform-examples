# Tests for the artifact bucket.
# Run with: terraform test
# The AWS provider is mocked, so no credentials are needed and nothing is created.

mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
    }
  }

  mock_data "aws_elastic_beanstalk_solution_stack" {
    defaults = {
      name = "64bit Amazon Linux 2023 v6.11.12 running Node.js 24"
    }
  }

  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }

  # Role ARNs must look like ARNs because the pipeline validates role_arn.
  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::123456789012:role/mock-role"
    }
  }

  # A check on the connection's status needs a known value, so these tests run
  # as a mocked apply.
  mock_resource "aws_codeconnections_connection" {
    defaults = {
      arn               = "arn:aws:codeconnections:us-east-1:123456789012:connection/11111111-2222-3333-4444-555555555555"
      connection_status = "AVAILABLE"
    }
  }
}

variables {
  region       = "us-east-1"
  github_owner = "octocat"
  github_repo  = "simple-web-app"
}

run "bucket_name_includes_the_app_name_and_account_id" {
  command = apply

  assert {
    condition     = aws_s3_bucket.artifacts.bucket == "web-app-artifacts-123456789012"
    error_message = "The bucket should be named <name>-artifacts-<account id>, which keeps it globally unique"
  }
}

run "longest_allowed_name_still_fits_the_bucket_name_limit" {
  command = apply
  variables {
    name = "abcdefghijklmnopqrstuvwxyzabcd"
  }

  assert {
    condition     = length(aws_s3_bucket.artifacts.bucket) <= 63
    error_message = "A 30-character name plus the suffix must fit the 63-character S3 bucket name limit"
  }
}

run "bucket_can_be_destroyed_with_its_artifacts" {
  command = apply

  assert {
    condition     = aws_s3_bucket.artifacts.force_destroy == true
    error_message = "force_destroy should be on, or terraform destroy fails once the pipeline has stored an artifact"
  }
}

run "bucket_carries_the_callers_tags_and_a_name_tag" {
  command = apply
  variables {
    tags = { team = "platform" }
  }

  assert {
    condition     = aws_s3_bucket.artifacts.tags["team"] == "platform" && aws_s3_bucket.artifacts.tags["Name"] == "web-app-artifacts-123456789012"
    error_message = "The bucket should carry the caller's tags and a Name tag"
  }
}

run "callers_name_tag_cannot_override_the_bucket_name_tag" {
  command = apply
  variables {
    tags = { Name = "hijacked" }
  }

  assert {
    condition     = aws_s3_bucket.artifacts.tags["Name"] == "web-app-artifacts-123456789012"
    error_message = "The module's own Name tag must win over the caller's"
  }
}

run "versioning_is_enabled" {
  command = apply

  assert {
    condition     = one(aws_s3_bucket_versioning.artifacts.versioning_configuration).status == "Enabled"
    error_message = "Versioning should be enabled"
  }
}

run "objects_are_encrypted_at_rest" {
  command = apply

  assert {
    condition     = one(one(aws_s3_bucket_server_side_encryption_configuration.artifacts.rule).apply_server_side_encryption_by_default).sse_algorithm == "AES256"
    error_message = "Objects should be encrypted with AES256"
  }
}

run "all_public_access_is_blocked" {
  command = apply

  assert {
    condition = alltrue([
      aws_s3_bucket_public_access_block.artifacts.block_public_acls,
      aws_s3_bucket_public_access_block.artifacts.block_public_policy,
      aws_s3_bucket_public_access_block.artifacts.ignore_public_acls,
      aws_s3_bucket_public_access_block.artifacts.restrict_public_buckets,
    ])
    error_message = "All four public access block settings should be on"
  }
}

run "old_artifacts_expire_after_30_days_by_default" {
  command = apply

  assert {
    condition     = one(aws_s3_bucket_lifecycle_configuration.artifacts.rule).status == "Enabled"
    error_message = "The lifecycle rule should be enabled"
  }

  assert {
    condition     = one(one(aws_s3_bucket_lifecycle_configuration.artifacts.rule).expiration).days == 30
    error_message = "Artifacts should expire after 30 days by default"
  }

  assert {
    condition     = one(one(aws_s3_bucket_lifecycle_configuration.artifacts.rule).noncurrent_version_expiration).noncurrent_days == 30
    error_message = "Old versions should expire after the same number of days"
  }
}

run "retention_follows_the_variable" {
  command = apply
  variables {
    artifact_retention_days = 7
  }

  assert {
    condition     = one(one(aws_s3_bucket_lifecycle_configuration.artifacts.rule).expiration).days == 7 && one(one(aws_s3_bucket_lifecycle_configuration.artifacts.rule).noncurrent_version_expiration).noncurrent_days == 7
    error_message = "artifact_retention_days should drive both expiry settings"
  }
}

run "failed_uploads_are_cleaned_up" {
  command = apply

  assert {
    condition     = one(one(aws_s3_bucket_lifecycle_configuration.artifacts.rule).abort_incomplete_multipart_upload).days_after_initiation == 7
    error_message = "Incomplete multipart uploads should be aborted after 7 days"
  }
}
