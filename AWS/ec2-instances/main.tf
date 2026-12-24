provider "aws" {
  region = var.region
}

module "ec2_instance" {
  source        = "../modules/ec2-instance"
  for_each      = var.instance_names
  name          = "webserver-${each.key}"
  ami           = var.ami
  instance_type = var.instance_type
  env           = var.env
}
