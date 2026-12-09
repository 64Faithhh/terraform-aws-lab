# A small private network (VPC) with one public and one private subnet.
# No NAT Gateway on purpose: it costs about $32/month. The private subnet
# shows the pattern; nothing runs there in this lab.

data "aws_availability_zones" "available" {
  # checkov:skip=CKV_AWS_394:Lab uses one AZ (names[0]); pinning a zone ID would hard-code the Region.
  state = "available"
}

resource "aws_vpc" "this" {
  # checkov:skip=CKV2_AWS_11:Flow logs cost money (log storage); lab skip.
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = { Name = "${var.name}-vpc" }
}

# Every VPC comes with a "default" security group that lets its members talk
# to each other and out to the internet. Nothing here uses it, so strip all
# its rules. Anything put in it by mistake gets no traffic. Free.
resource "aws_default_security_group" "this" {
  vpc_id = aws_vpc.this.id

  # Empty on purpose: no traffic in, no traffic out.
  ingress = []
  egress  = []

  tags = { Name = "${var.name}-default-locked" }
}

# The internet gateway is the VPC's door to the internet. Free.
resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = { Name = "${var.name}-igw" }
}

resource "aws_subnet" "public" {
  # checkov:skip=CKV_AWS_130:By design: public subnet for the web server; no NAT or load balancer (cost).
  vpc_id                  = aws_vpc.this.id
  cidr_block              = var.public_subnet_cidr
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true

  tags = { Name = "${var.name}-public" }
}

resource "aws_subnet" "private" {
  vpc_id                  = aws_vpc.this.id
  cidr_block              = var.private_subnet_cidr
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = false

  tags = { Name = "${var.name}-private" }
}

# Public route table: anything not inside the VPC goes out the internet gateway.
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.this.id
  }

  tags = { Name = "${var.name}-public-rt" }
}

# Private route table: no internet route at all. Traffic stays inside the VPC.
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.this.id

  # Empty on purpose: Terraform removes any internet route someone adds by hand.
  route = []

  tags = { Name = "${var.name}-private-rt" }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}
