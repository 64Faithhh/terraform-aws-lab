variable "name" {
  description = "Name prefix for the server's resources."
  type        = string
}

variable "enabled" {
  description = "Turn the server on (true) or off (false). Off = no hourly cost."
  type        = bool
  default     = false
}

variable "vpc_id" {
  description = "VPC the server's security group belongs to."
  type        = string
}

variable "subnet_id" {
  description = "Public subnet to put the server in."
  type        = string
}

variable "allowed_http_cidr" {
  description = "Who may open the web page, as a CIDR. Use your own IP + /32, e.g. 203.0.113.10/32."
  type        = string

  validation {
    condition     = can(cidrhost(var.allowed_http_cidr, 0))
    error_message = "allowed_http_cidr must be a CIDR like 203.0.113.10/32 (your IP plus /32)."
  }
}

variable "instance_type" {
  description = "Server size. t3.micro is free-tier eligible."
  type        = string
  default     = "t3.micro"
}
