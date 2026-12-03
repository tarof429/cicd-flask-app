provider "aws" {
  region = "us-west-2"

  assume_role {
    role_arn = var.role_arn
  }
}

data "aws_ami" "ubuntu" {
  most_recent = true

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-resolute-26.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  owners = ["099720109477"] # Canonical
}

data "aws_security_group" "selected" {
  name = var.security_group_name
}

resource "aws_instance" "web" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = "t3.micro"
  key_name                    = var.key_name
  vpc_security_group_ids      = [data.aws_security_group.selected.id]
  associate_public_ip_address = true

  tags = {
    Name = "MyVM"
  }
}
