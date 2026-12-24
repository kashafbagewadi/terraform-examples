terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
  required_version = ">= 1.15"
}

provider "aws" {
  region = "us-east-1"
}

# Getting the AMI id of an Ubuntu server from AWS SSM Parameter store
data "aws_ssm_parameter" "ami" {
  name = "/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id"
}

resource "aws_vpc" "web-vpc" {
  cidr_block = var.vpc-cidr
}

resource "aws_subnet" "public-subnet" {
  vpc_id                  = aws_vpc.web-vpc.id
  cidr_block              = var.subnet-cidr
  availability_zone       = var.az
  map_public_ip_on_launch = true
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.web-vpc.id
}

resource "aws_route_table" "public-RT" {
  vpc_id = aws_vpc.web-vpc.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }
}

resource "aws_route_table_association" "public-RTA" {
  subnet_id      = aws_subnet.public-subnet.id
  route_table_id = aws_route_table.public-RT.id
}

resource "aws_security_group" "web-SG" {
  name   = "web-sg"
  vpc_id = aws_vpc.web-vpc.id
  ingress {
    description = "HTTP from internet"
    from_port   = "80"
    to_port     = "80"
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    description = "SSH from myIP"
    from_port   = "22"
    to_port     = "22"
    protocol    = "tcp"
    cidr_blocks = [var.myIP] #replace this with your IP
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = {
    Name = "web-sg"
  }
}

resource "aws_key_pair" "kp" {
  key_name   = "fastapi-kp"
  public_key = file("~/.ssh/id_rsa.pub") # replace it with your public ssh key
}

resource "aws_instance" "web-server" {
  ami                    = data.aws_ssm_parameter.ami.value
  instance_type          = var.instance_type
  key_name               = aws_key_pair.kp.key_name
  subnet_id              = aws_subnet.public-subnet.id
  vpc_security_group_ids = [aws_security_group.web-SG.id]

  connection {
    type        = "ssh"
    user        = "ubuntu"
    private_key = file("~/.ssh/id_rsa") # replace with your private ssh key
    host        = self.public_ip
  }

  # File provisioners run first so the app exists before the service starts.
  # Files go to /tmp because the ubuntu user cannot write to /opt directly.
  provisioner "file" {
    source      = "${path.module}/app.py"
    destination = "/tmp/app.py"
  }

  # systemd unit keeps uvicorn running after the SSH session closes and
  # restarts it on reboot. CAP_NET_BIND_SERVICE lets a non-root user bind port 80.
  provisioner "file" {
    content     = <<-EOT
        [Unit]
        Description=FastAPI app
        After=network.target

        [Service]
        User=ubuntu
        WorkingDirectory=/opt/api
        ExecStart=/opt/api/venv/bin/uvicorn app:app --host 0.0.0.0 --port 80
        AmbientCapabilities=CAP_NET_BIND_SERVICE
        Restart=always

        [Install]
        WantedBy=multi-user.target
    EOT
    destination = "/tmp/fastapi.service"
  }

  # Remote-exec Provisioner to install dependencies and start the app
  provisioner "remote-exec" {
    inline = [
      "echo 'Hello from remote instance!'",
      # Wait for cloud-init so it does not hold the apt lock
      "cloud-init status --wait",
      "sudo apt-get update -y",
      "sudo DEBIAN_FRONTEND=noninteractive apt-get install -y python3 python3-pip python3-venv",
      "sudo mkdir -p /opt/api",
      "sudo chown ubuntu:ubuntu /opt/api",
      "mv /tmp/app.py /opt/api/app.py",
      "python3 -m venv /opt/api/venv",
      "/opt/api/venv/bin/pip install fastapi uvicorn",
      "sudo mv /tmp/fastapi.service /etc/systemd/system/fastapi.service",
      "sudo systemctl daemon-reload",
      "sudo systemctl enable --now fastapi.service",
    ]
  }
}
