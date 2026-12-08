provider "aws" {
  region = "us-west-2"

  assume_role {
    role_arn = var.role_arn
  }
}

resource "aws_vpc" "cicd-flask-app-vpc" {
  cidr_block           = var.vpc_cidr_block
  enable_dns_hostnames = "true"

  tags = {
    Name = "cicd-flask-app-vpc"
  }
}

resource "aws_subnet" "cicd-flask-app-public-subnet" {
  vpc_id                  = aws_vpc.cicd-flask-app-vpc.id
  cidr_block              = var.public_cidr_block
  availability_zone       = "us-west-2a"
  map_public_ip_on_launch = "true"

  tags = {
    Name = "cicd-flask-app-public-subnet"
  }
}

resource "aws_subnet" "cicd-flask-app-private-subnet-1" {
  vpc_id            = aws_vpc.cicd-flask-app-vpc.id
  cidr_block        = var.private_cidr_block_1
  availability_zone = "us-west-2a"

  tags = {
    Name = "cicd-flask-app-private-subnet-1"
  }
}

resource "aws_subnet" "cicd-flask-app-private-subnet-2" {
  vpc_id            = aws_vpc.cicd-flask-app-vpc.id
  cidr_block        = var.private_cidr_block_2
  availability_zone = "us-west-2b"

  tags = {
    Name = "cicd-flask-app-private-subnet-2"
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

resource "aws_route_table_association" "cicd-flask-app-rt-private-1" {
  route_table_id = aws_route_table.cicd-flask-app-private-rt.id
  subnet_id      = aws_subnet.cicd-flask-app-private-subnet-1.id
}

resource "aws_route_table_association" "cicd-flask-app-rt-private-2" {
  route_table_id = aws_route_table.cicd-flask-app-private-rt.id
  subnet_id      = aws_subnet.cicd-flask-app-private-subnet-2.id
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

resource "aws_db_subnet_group" "cicd-flask-app-subnet-group" {
  name        = "cicd-flask-app-subnet-group"
  description = "Subnet group for the database"
  subnet_ids  = [aws_subnet.cicd-flask-app-private-subnet-1.id, aws_subnet.cicd-flask-app-private-subnet-2.id]

  tags = {
    Name = "cicd-flask-app DB subnet group"
  }
}

resource "aws_security_group" "cicd-flask-app-db" {
  name        = "cicd-flask-app-db"
  description = "Allow access to database"
  vpc_id      = aws_vpc.cicd-flask-app-vpc.id

  tags = {
    Name : "cicd-flask-app-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "allow_db_access_from_instance" {
  security_group_id = aws_security_group.cicd-flask-app-db.id
  cidr_ipv4         = "${aws_instance.web.private_ip}/32"
  from_port         = 5432
  to_port           = 5432
  ip_protocol       = "tcp"
}


resource "aws_db_instance" "db" {
  allocated_storage      = 10
  db_name                = var.db_name
  engine                 = "postgres"
  engine_version         = "18"
  instance_class         = "db.t3.micro"
  username               = var.db_username
  password               = var.db_password
  skip_final_snapshot    = true
  storage_encrypted      = true
  identifier             = "cicd-flask-app-db"
  vpc_security_group_ids = [aws_security_group.cicd-flask-app-db.id]
  db_subnet_group_name   = aws_db_subnet_group.cicd-flask-app-subnet-group.name
}