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
  #gateway_id     = aws_internet_gateway.gw.id
  subnet_id      = aws_subnet.cicd-flask-app-public-subnet.id
  route_table_id = aws_route_table.cicd-flask-app-public-rt.id
}

resource "aws_route_table_association" "cicd-flask-app-rt-private" {
  route_table_id = aws_route_table.cicd-flask-app-private-rt.id
  subnet_id      = aws_subnet.cicd-flask-app-private-subnet.id
}

