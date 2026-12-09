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
