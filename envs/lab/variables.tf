variable "region" {
  description = "AWS region for the lab."
  type        = string
  default     = "us-east-2"
}

variable "project" {
  description = "Project name, used in resource names and tags."
  type        = string
  default     = "terraform-aws-lab"
}

variable "owner" {
  description = "Your name or GitHub handle, for the Owner tag."
  type        = string
}

variable "enable_web_server" {
  description = "true = server on (costs ~1-2 cents/hour), false = off (free)."
  type        = bool
  default     = false
}

variable "allowed_http_cidr" {
  description = "Your public IP + /32, e.g. 203.0.113.10/32. Only this can open the page."
  type        = string
  sensitive   = true # hidden in plan output (plans are posted on public PRs)
}

variable "alert_email" {
  description = "Email for budget alerts."
  type        = string
  sensitive   = true # hidden in plan output (plans are posted on public PRs)
}

variable "budget_limit_usd" {
  description = "Monthly budget in USD."
  type        = string
  default     = "1"
}
