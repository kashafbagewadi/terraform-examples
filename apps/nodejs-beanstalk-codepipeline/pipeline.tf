
resource "aws_codeconnections_connection" "github" {
  name          = var.name
  provider_type = "GitHub"
  tags          = var.tags
}

check "github_connection_authorized" {
  assert {
    condition     = aws_codeconnections_connection.github.connection_status == "AVAILABLE"
    error_message = "The GitHub connection is still PENDING. In the AWS console open Developer Tools > Settings > Connections, select it and choose 'Update pending connection'."
  }
}

resource "aws_codepipeline" "this" {
  name          = "${var.name}-pipeline"
  role_arn      = aws_iam_role.pipeline_role.arn
  tags          = var.tags
  pipeline_type = "V1"

  artifact_store {
    location = aws_s3_bucket.artifacts.bucket
    type     = "S3"
  }

  stage {
    name = "Source"

    action {
      name             = "Source"
      category         = "Source"
      owner            = "AWS"
      provider         = "CodeStarSourceConnection"
      version          = "1"
      output_artifacts = ["source_output"]

      configuration = {
        ConnectionArn        = aws_codeconnections_connection.github.arn
        FullRepositoryId     = "${var.github_owner}/${var.github_repo}"
        BranchName           = var.github_branch
        OutputArtifactFormat = "CODE_ZIP"
      }
    }
  }

  stage {
    name = "Deploy"

    action {
      name            = "Deploy"
      category        = "Deploy"
      owner           = "AWS"
      provider        = "ElasticBeanstalk"
      version         = "1"
      input_artifacts = ["source_output"]

      configuration = {
        ApplicationName = aws_elastic_beanstalk_application.this.name
        EnvironmentName = aws_elastic_beanstalk_environment.this.name
      }
    }
  }
}
