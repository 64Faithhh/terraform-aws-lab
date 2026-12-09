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
