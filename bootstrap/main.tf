# Bootstrap: run ONCE to make the S3 bucket that stores Terraform's state
# (its memory of what it built). This folder keeps its own state locally,
# because the bucket it creates can't exist before it's created.

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = var.project
      ManagedBy = "Terraform"
    }
  }
}

resource "aws_s3_bucket" "state" {
  # checkov:skip=CKV_AWS_18:Access logs need a second bucket; overkill for a one-person lab.
  # checkov:skip=CKV_AWS_144:Cross-Region replication is not allowed in this AWS project (one Region).
  # checkov:skip=CKV_AWS_145:AES256 already encrypts at rest; a KMS key adds cost and key admin.
  # checkov:skip=CKV2_AWS_62:Nothing listens for bucket events, so notifications add nothing.
  # AWS adds a random suffix so the name is unique worldwide.
  bucket_prefix = "tf-state-${var.project}-"

  # Lab only: lets "terraform destroy" delete the bucket even though
  # versioning keeps old copies of the state inside it.
  force_destroy = true
}

# Keep every old version of the state file, so a bad change can be undone.
resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Encrypt the state at rest.
resource "aws_s3_bucket_server_side_encryption_configuration" "state" {
  bucket = aws_s3_bucket.state.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Nobody on the internet can ever read this bucket.
resource "aws_s3_bucket_public_access_block" "state" {
  bucket = aws_s3_bucket.state.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Clean up old copies: keep the newest 10 old versions of the state forever,
# delete older ones after 90 days, and clear half-finished uploads. Free.
resource "aws_s3_bucket_lifecycle_configuration" "state" {
  bucket = aws_s3_bucket.state.id

  rule {
    id     = "tidy-old-state-versions"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days           = 90
      newer_noncurrent_versions = 10
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }

  # Versioning must be on before lifecycle rules for old versions apply.
  depends_on = [aws_s3_bucket_versioning.state]
}

# Lets GitHub Actions run "terraform plan" on pull requests with a
# read-only role and no stored AWS keys. Lives here (not in envs/lab) so
# destroying the lab never removes CI's own login.
module "github_oidc" {
  source = "../modules/github_oidc"

  name             = var.project
  github_repo      = var.github_repo
  region           = var.region
  state_bucket_arn = aws_s3_bucket.state.arn
  lab_prefix       = var.project
}
