output "environment_url" {
  value       = "http://${aws_elastic_beanstalk_environment.this.cname}"
  description = "The URL of the Elastic Beanstalk environment."
}

output "pipeline_name" {
  value       = aws_codepipeline.this.name
  description = "The name of AWS CodePipeline."
}

output "artifact_bucket" {
  value       = aws_s3_bucket.artifacts.bucket
  description = "The S3 bucket which stores CodePipeline artifacts."
}

output "github_connection_arn" {
  value       = aws_codeconnections_connection.github.arn
  description = "The connection ARN for GitHub connection."
}

output "github_connection_status" {
  value       = aws_codeconnections_connection.github.connection_status
  description = "The connection status of GitHub."
}
