# IAM role = the server's own login. It lets AWS Systems Manager (SSM)
# connect to the server from your browser, so no SSH key or port 22 is needed.

resource "aws_iam_role" "ssm" {
  name_prefix = "${var.name}-ssm-"

  # Only EC2 servers may use this role.
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })
}

# AWS's ready-made, least-privilege policy for Session Manager.
resource "aws_iam_role_policy_attachment" "ssm_core" {
  role       = aws_iam_role.ssm.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# An instance profile is how a role gets attached to a server.
resource "aws_iam_instance_profile" "ssm" {
  name_prefix = "${var.name}-ssm-"
  role        = aws_iam_role.ssm.name
}
