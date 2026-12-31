# Lets GitHub Actions log in to AWS WITHOUT stored keys (OIDC).
# GitHub hands each workflow run a short-lived signed token; AWS checks it
# and gives back temporary credentials (1 hour max) for the role below.
# The role can only READ, so a pull request can run "terraform plan" but
# never change anything. Free: IAM costs nothing.

data "aws_caller_identity" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
  github_url = "token.actions.githubusercontent.com"

  # Only pull requests in this one repo may use the role.
  allowed_subject = "repo:${var.github_repo}:pull_request"
}

# AWS's "trust GitHub" link. One per AWS account.
# No thumbprint needed: AWS checks GitHub's certificate itself.
resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://${local.github_url}"
  client_id_list = ["sts.amazonaws.com"]
}

resource "aws_iam_role" "plan" {
  name                 = "${var.name}-github-plan"
  description          = "Read-only: GitHub Actions runs terraform plan on pull requests."
  max_session_duration = 3600

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRoleWithWebIdentity"
      Principal = { Federated = aws_iam_openid_connect_provider.github.arn }
      Condition = {
        StringEquals = {
          "${local.github_url}:aud" = "sts.amazonaws.com"
          "${local.github_url}:sub" = local.allowed_subject
        }
      }
    }]
  })
}

# Exactly what "terraform plan" for envs/lab needs to read. No write actions.
# Plan runs with -lock=false, so it never writes a lock file either.
resource "aws_iam_role_policy" "plan_read_only" {
  # checkov:skip=CKV_AWS_355:Only ec2:Describe* uses "*": read-only, and EC2 Describe calls can't be scoped to resources.
  name = "terraform-plan-read-only"
  role = aws_iam_role.plan.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "ReadStateBucket"
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = var.state_bucket_arn
      },
      {
        Sid      = "ReadLabState"
        Effect   = "Allow"
        Action   = ["s3:GetObject"]
        Resource = "${var.state_bucket_arn}/${var.state_key}"
      },
      {
        # EC2 "Describe" calls can't be limited to single resources.
        Sid      = "ReadNetworkAndServer"
        Effect   = "Allow"
        Action   = ["ec2:Describe*"]
        Resource = "*"
      },
      {
        Sid    = "ReadLabIam"
        Effect = "Allow"
        Action = [
          "iam:GetRole",
          "iam:ListRolePolicies",
          "iam:ListAttachedRolePolicies",
          "iam:GetInstanceProfile",
        ]
        Resource = [
          "arn:aws:iam::${local.account_id}:role/${var.lab_prefix}-*",
          "arn:aws:iam::${local.account_id}:instance-profile/${var.lab_prefix}-*",
        ]
      },
      {
        Sid      = "ReadLabBudget"
        Effect   = "Allow"
        Action   = ["budgets:ViewBudget", "budgets:ListTagsForResource"]
        Resource = "arn:aws:budgets::${local.account_id}:budget/${var.lab_prefix}-*"
      },
      {
        Sid      = "ReadAmiId"
        Effect   = "Allow"
        Action   = ["ssm:GetParameter", "ssm:GetParameters"]
        Resource = "arn:aws:ssm:${var.region}::parameter/aws/service/ami-amazon-linux-latest/*"
      },
    ]
  })
}
