resource "aws_instance" "web" {
  ami                         = var.ami
  instance_type               = var.instance_type
  associate_public_ip_address = true
  #key_name = aws_key_pair.key-pair.key_name
  tags = {
    Name        = var.name
    Environment = var.env
  }
}

# resource "aws_key_pair" "key-pair" {
#   key_name = "webserver-key"
#   public_key = file("~/.ssh/id_rsa.pub")
# }
