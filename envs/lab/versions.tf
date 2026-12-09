terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # Remote state: Terraform's memory lives in the S3 bucket made by bootstrap/.
  # Bucket name and region come from backend.hcl (not committed):
  #   terraform init -backend-config=backend.hcl
  # use_lockfile = S3 lock file, so two runs can't change things at once.
  backend "s3" {
    key          = "lab/terraform.tfstate"
    encrypt      = true
    use_lockfile = true
  }
}
