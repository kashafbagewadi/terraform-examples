resource "aws_instance" "example" {
  ami = var.ami
  instance_type = var.instance_type
  associate_public_ip_address = true
  #key_name = aws_key_pair.key-pair.key_name
  tags = {
    Name = var.name
    Environment = var.env
  }
}

# resource "aws_key_pair" "key-pair" {
#   key_name = "deployer-key"
#   public_key = file("~/.ssh/deployer-key.pub")
# }

### Remote backend - S3 bucket
resource "aws_s3_bucket" "tf-state-bucket" {
  bucket = "terraform-state-bucket-${var.env}"
}

### Remote backend - DynamoDB lock table
resource "aws_dynamodb_table" "tf-state-lock-table" {
  name = "terraform-state-lock-table-${var.env}"
  billing_mode = "PAY_PER_REQUEST"
  hash_key = "LockID"
  attribute {
    name = "LockID"
    type = "S"
  }
}
