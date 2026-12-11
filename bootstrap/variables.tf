variable "project" {
  description = "Short name used in the bucket name and tags."
  type        = string
  default     = "terraform-aws-lab"
}

variable "region" {
  description = "AWS region for the state bucket."
  type        = string
  default     = "us-east-2"
}

variable "github_repo" {
  description = "GitHub repo whose pull requests may run terraform plan, as owner@OWNER_ID/name@REPO_ID (IDs from api.github.com/repos/OWNER/NAME)."
  type        = string
  default     = "64Faithhh@181407575/terraform-aws-lab@1489240281"
}
