provider "aws" {
  region = "us-west-2"

  assume_role {
    role_arn = var.role_arn
  }
}

resource "aws_vpc" "cicd-flask-app-vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = "true"

  tags = {
    Name = "cicd-flask-app-vpc"
  }
}

resource "aws_subnet" "cicd-flask-app-public-subnet" {
  vpc_id                  = aws_vpc.cicd-flask-app-vpc.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "us-west-2a"
  map_public_ip_on_launch = "true"

  tags = {
    Name = "cicd-flask-app-public-subnet"
  }
}

resource "aws_subnet" "cicd-flask-app-private-subnet" {
  vpc_id            = aws_vpc.cicd-flask-app-vpc.id
  cidr_block        = "10.0.2.0/24"
  availability_zone = "us-west-2b"

  tags = {
    Name = "cicd-flask-app-private-subnet"
  }
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.cicd-flask-app-vpc.id

  tags = {
    Name = "cicd-flask-app-igw"
  }
}

resource "aws_route_table" "cicd-flask-app-public-rt" {
  vpc_id = aws_vpc.cicd-flask-app-vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }

  tags = {
    Name = "cicd-flask-app-public-rt"
  }
}

resource "aws_route_table" "cicd-flask-app-private-rt" {
  vpc_id = aws_vpc.cicd-flask-app-vpc.id

  tags = {
    Name = "cicd-flask-app-private-rt"
  }
}

resource "aws_route_table_association" "cicd-flask-app-rt-public" {
  subnet_id      = aws_subnet.cicd-flask-app-public-subnet.id
  route_table_id = aws_route_table.cicd-flask-app-public-rt.id
}

resource "aws_route_table_association" "cicd-flask-app-rt-private" {
  route_table_id = aws_route_table.cicd-flask-app-private-rt.id
  subnet_id      = aws_subnet.cicd-flask-app-private-subnet.id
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
  vpc_security_group_ids      = [aws_security_group.cicd-flask-app-sg.id]
  associate_public_ip_address = true
  subnet_id                   = aws_subnet.cicd-flask-app-public-subnet.id

  tags = {
    Name = "cicd-flask-app-vm"
  }
}

data "http" "my_public_ip" {
  url                = "https://icanhazip.com"
  request_timeout_ms = 5000
}

locals {
  my_public_ip = chomp(data.http.my_public_ip.response_body)
}

resource "aws_security_group" "cicd-flask-app-sg" {
  name        = "cicd-flask-app-sg"
  description = "Allow all inbound traffic from my host and all outbound traffic"
  vpc_id      = aws_vpc.cicd-flask-app-vpc.id

  tags = {
    Name : "cicd-flask-app-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "allow_ssh_from_my_ip" {
  security_group_id = aws_security_group.cicd-flask-app-sg.id
  cidr_ipv4         = "${local.my_public_ip}/32"
  from_port         = 22
  to_port           = 22
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "allow_web_from_my_ip" {
  security_group_id = aws_security_group.cicd-flask-app-sg.id
  cidr_ipv4         = "${local.my_public_ip}/32"
  from_port         = 5000
  to_port           = 5000
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "allow_mailpit_from_my_ip" {
  security_group_id = aws_security_group.cicd-flask-app-sg.id
  cidr_ipv4         = "${local.my_public_ip}/32"
  from_port         = 8025
  to_port           = 8025
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "allow_pingfrom_my_ip" {
  security_group_id = aws_security_group.cicd-flask-app-sg.id
  cidr_ipv4         = "${local.my_public_ip}/32"
  from_port         = 8
  to_port           = 0
  ip_protocol       = "icmp"
}

resource "aws_vpc_security_group_egress_rule" "allow_all_traffic_ipv4" {
  security_group_id = aws_security_group.cicd-flask-app-sg.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1" # semantically equivalent to all ports
}

resource "aws_vpc_security_group_egress_rule" "allow_all_traffic_ipv6" {
  security_group_id = aws_security_group.cicd-flask-app-sg.id
  cidr_ipv6         = "::/0"
  ip_protocol       = "-1" # semantically equivalent to all ports
}