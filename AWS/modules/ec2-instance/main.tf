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