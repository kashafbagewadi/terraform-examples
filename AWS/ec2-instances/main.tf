provider "aws" {
  region = "us-east-1"
}

module "ec2_instance" {
  source        = "../modules/ec2-instance"
  for_each      = toset(["one", "two", "three"])
  name          = "webserver-${each.key}"
  ami           = "ami-03bb220679d2049ac"
  instance_type = "t3.micro"
  env           = "dev"
}