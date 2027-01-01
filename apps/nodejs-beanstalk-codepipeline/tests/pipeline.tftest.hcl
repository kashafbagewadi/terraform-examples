# Tests for the GitHub connection, the pipeline and the pipeline's IAM role.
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

run "authorized_connection_passes_the_check" {
  command = apply
}

run "connection_is_a_github_connection_named_after_the_app" {
  command = apply

  assert {
    condition     = aws_codeconnections_connection.github.name == "web-app" && aws_codeconnections_connection.github.provider_type == "GitHub"
    error_message = "The connection should be a GitHub connection named var.name"
  }
}

run "longest_allowed_name_fits_the_connection_name_limit" {
  command = apply
  variables {
    name = "abcdefghijklmnopqrstuvwxyzabcd"
  }

  assert {
    condition     = length(aws_codeconnections_connection.github.name) <= 32
    error_message = "Connection names are limited to 32 characters, and var.name can be 30"
  }
}

run "pipeline_is_named_after_the_app_and_uses_the_pipeline_role" {
  command = apply

  assert {
    condition     = aws_codepipeline.this.name == "web-app-pipeline" && aws_codepipeline.this.pipeline_type == "V1"
    error_message = "The pipeline should be <name>-pipeline, and its type should be set explicitly because V1 and V2 are priced differently"
  }

  assert {
    condition     = aws_codepipeline.this.role_arn == aws_iam_role.pipeline_role.arn
    error_message = "The pipeline should run as the pipeline role created here"
  }
}

run "pipeline_stores_artifacts_in_the_bucket_created_here" {
  command = apply

  assert {
    condition     = one(aws_codepipeline.this.artifact_store).location == aws_s3_bucket.artifacts.bucket && one(aws_codepipeline.this.artifact_store).type == "S3"
    error_message = "The artifact store should be the S3 bucket created here, by reference"
  }
}

run "pipeline_has_a_source_stage_then_a_deploy_stage" {
  command = apply

  assert {
    condition     = [for s in aws_codepipeline.this.stage : s.name] == ["Source", "Deploy"]
    error_message = "The stages should be Source and then Deploy, in that order"
  }
}

run "source_action_reads_the_github_repo_through_the_connection" {
  command = apply

  assert {
    condition = (
      one(one([for s in aws_codepipeline.this.stage : s if s.name == "Source"]).action).owner == "AWS"
      && one(one([for s in aws_codepipeline.this.stage : s if s.name == "Source"]).action).provider == "CodeStarSourceConnection"
    )
    error_message = "The source should use the CodeStarSourceConnection action, not the deprecated OAuth GitHub action"
  }

  assert {
    condition     = one(one([for s in aws_codepipeline.this.stage : s if s.name == "Source"]).action).configuration == tomap({ ConnectionArn = aws_codeconnections_connection.github.arn, FullRepositoryId = "octocat/simple-web-app", BranchName = "main", OutputArtifactFormat = "CODE_ZIP" })
    error_message = "The source action should point at the connection, owner/repo and branch, and output a zip"
  }
}

run "github_owner_repo_and_branch_reach_the_source_action" {
  command = apply
  variables {
    github_owner  = "other-owner"
    github_repo   = "other-repo"
    github_branch = "release/1.0"
  }

  assert {
    condition     = one(one([for s in aws_codepipeline.this.stage : s if s.name == "Source"]).action).configuration["FullRepositoryId"] == "other-owner/other-repo" && one(one([for s in aws_codepipeline.this.stage : s if s.name == "Source"]).action).configuration["BranchName"] == "release/1.0"
    error_message = "github_owner, github_repo and github_branch should be passed to the source action"
  }
}

run "deploy_action_targets_the_beanstalk_environment_created_here" {
  command = apply

  assert {
    condition = (
      one(one([for s in aws_codepipeline.this.stage : s if s.name == "Deploy"]).action).provider == "ElasticBeanstalk"
      && one(one([for s in aws_codepipeline.this.stage : s if s.name == "Deploy"]).action).owner == "AWS"
    )
    error_message = "The deploy should use the ElasticBeanstalk action"
  }

  assert {
    condition     = one(one([for s in aws_codepipeline.this.stage : s if s.name == "Deploy"]).action).configuration == tomap({ ApplicationName = aws_elastic_beanstalk_application.this.name, EnvironmentName = aws_elastic_beanstalk_environment.this.name })
    error_message = "The deploy action should use the application and environment names created here, by reference"
  }
}

run "deploy_action_consumes_what_the_source_action_produces" {
  command = apply

  assert {
    condition     = one(one([for s in aws_codepipeline.this.stage : s if s.name == "Deploy"]).action).input_artifacts == one(one([for s in aws_codepipeline.this.stage : s if s.name == "Source"]).action).output_artifacts
    error_message = "The deploy action's input artifact must be the source action's output artifact"
  }
}

run "pipeline_and_connection_carry_the_callers_tags" {
  command = apply
  variables {
    tags = { team = "platform" }
  }

  assert {
    condition     = aws_codepipeline.this.tags["team"] == "platform" && aws_codeconnections_connection.github.tags["team"] == "platform" && aws_iam_role.pipeline_role.tags["team"] == "platform"
    error_message = "The pipeline, the connection and the pipeline role should carry the caller's tags"
  }
}

run "pipeline_role_is_assumed_by_codepipeline" {
  command = apply

  assert {
    condition     = aws_iam_role.pipeline_role.name == "web-app-codepipeline" && one(one(data.aws_iam_policy_document.pipeline_assume.statement).principals).identifiers == toset(["codepipeline.amazonaws.com"])
    error_message = "Only CodePipeline should be able to assume the pipeline role"
  }

  assert {
    condition     = aws_iam_role_policy.pipeline.role == aws_iam_role.pipeline_role.id
    error_message = "The pipeline policy should be attached to the pipeline role"
  }
}

run "pipeline_policy_is_scoped_to_what_the_pipeline_uses" {
  command = apply

  assert {
    condition     = one([for s in data.aws_iam_policy_document.pipeline.statement : s if s.sid == "UseGitHubConnection"]).actions == toset(["codeconnections:UseConnection", "codestar-connections:UseConnection"])
    error_message = "Both UseConnection actions are needed, as AWS documents for connection-based source actions"
  }

  assert {
    condition     = one([for s in data.aws_iam_policy_document.pipeline.statement : s if s.sid == "UseGitHubConnection"]).resources == toset([aws_codeconnections_connection.github.arn])
    error_message = "UseConnection should be limited to this connection"
  }

  assert {
    condition     = one([for s in data.aws_iam_policy_document.pipeline.statement : s if s.sid == "ArtifactBucket"]).resources == toset([aws_s3_bucket.artifacts.arn, "${aws_s3_bucket.artifacts.arn}/*"])
    error_message = "Artifact access should be limited to the artifact bucket"
  }

  assert {
    condition     = one([for s in data.aws_iam_policy_document.pipeline.statement : s if s.sid == "PassBeanstalkRoles"]).resources == toset([aws_iam_role.instance_role.arn, aws_iam_role.service_role.arn])
    error_message = "iam:PassRole should be limited to the two Beanstalk roles"
  }
}

run "only_the_deploy_statement_uses_a_wildcard_resource_and_unused_services_are_absent" {
  command = apply

  assert {
    condition     = alltrue([for s in data.aws_iam_policy_document.pipeline.statement : !contains(s.resources, "*") if s.sid != "DeployToElasticBeanstalk"])
    error_message = "Only the documented Beanstalk deploy statement should use Resource *"
  }

  assert {
    condition     = !anytrue([for s in data.aws_iam_policy_document.pipeline.statement : anytrue([for a in s.actions : startswith(a, "codecommit:") || startswith(a, "codebuild:")])])
    error_message = "The pipeline has no CodeCommit or CodeBuild action, so it should not be granted those services"
  }
}
