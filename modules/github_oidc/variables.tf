variable "name" {
  description = "Name prefix for the role, e.g. terraform-aws-lab."
  type        = string
}

variable "github_repo" {
  description = <<-EOT
    GitHub repo allowed to use the role, as it appears in the OIDC "sub" claim.
    Repos made after 15 July 2026 use owner@OWNER_ID/name@REPO_ID (IDs never
    change, so a renamed or re-created repo can't take over). Older: owner/name.
  EOT
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9-]+(@[0-9]+)?/[A-Za-z0-9._-]+(@[0-9]+)?$", var.github_repo))
    error_message = "github_repo must look like owner@123/name@456 or owner/name."
  }
}

variable "region" {
  description = "The one AWS Region the lab lives in."
  type        = string
}

variable "state_bucket_arn" {
  description = "ARN of the S3 bucket that holds Terraform state."
  type        = string
}

variable "state_key" {
  description = "Path of the lab's state file inside the bucket."
  type        = string
  default     = "lab/terraform.tfstate"
}

variable "lab_prefix" {
  description = "Name prefix of the lab's IAM roles and budget; the role may only read those."
  type        = string
}
