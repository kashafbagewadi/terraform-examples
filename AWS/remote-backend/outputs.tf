output "bucket_name" {
  value       = aws_s3_bucket.tf-state-bucket.id
  description = "Name of the S3 bucket holding Terraform state"
}

output "lock_table_name" {
  value       = aws_dynamodb_table.tf-state-lock-table.name
  description = "Name of the DynamoDB table used for state locking"
}
