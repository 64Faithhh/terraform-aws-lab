# One small web server. Only the server itself costs money per hour, so it
# exists only when var.enabled = true. The security group and IAM role are
# free, so they always stay.

# Latest Amazon Linux 2023 image ID, published by AWS.
data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

# Security group = the server's firewall.
resource "aws_security_group" "web" {
  name_prefix = "${var.name}-web-"
  description = "HTTP from one allowed range; no SSH"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.name}-web-sg" }

  lifecycle {
    create_before_destroy = true
  }
}

# The ONLY way in: HTTP (port 80) from your IP. No SSH (port 22).
resource "aws_vpc_security_group_ingress_rule" "http" {
  security_group_id = aws_security_group.web.id
  description       = "HTTP from allowed range"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_ipv4         = var.allowed_http_cidr
}

# Let the server reach out (package updates, SSM).
resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.web.id
  description       = "All outbound"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_instance" "this" {
  count = var.enabled ? 1 : 0

  ami                    = data.aws_ssm_parameter.al2023.value
  instance_type          = var.instance_type
  subnet_id              = var.subnet_id
  vpc_security_group_ids = [aws_security_group.web.id]
  iam_instance_profile   = aws_iam_instance_profile.ssm.name
  user_data              = file("${path.module}/user_data.sh")

  # IMDSv2: blocks a common way attackers steal a server's credentials.
  metadata_options {
    http_tokens = "required"
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = 8
    encrypted   = true
  }

  tags = { Name = "${var.name}-web" }
}
