provider "aws" {
  region = var.region

  # Every resource gets these tags, so you can find (and cost) the lab easily.
  default_tags {
    tags = {
      Project   = var.project
      Owner     = var.owner
      ManagedBy = "Terraform"
    }
  }
}
