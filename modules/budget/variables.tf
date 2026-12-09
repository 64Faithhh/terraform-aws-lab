variable "name" {
  description = "Name prefix for the budget."
  type        = string
}

variable "limit_usd" {
  description = "Monthly budget in US dollars, as a string (AWS wants it that way)."
  type        = string
  default     = "1"

  validation {
    condition     = can(tonumber(var.limit_usd)) && tonumber(var.limit_usd) > 0
    error_message = "limit_usd must be a positive number, like \"1\"."
  }
}

variable "alert_email" {
  description = "Email that gets the budget alerts. Set it in terraform.tfvars (not committed)."
  type        = string

  validation {
    condition     = can(regex("^[^@[:space:]]+@[^@[:space:]]+[.][^@[:space:]]+$", var.alert_email))
    error_message = "alert_email must look like an email address, like you@example.com."
  }
}
