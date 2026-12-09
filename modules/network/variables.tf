variable "name" {
  description = "Name prefix for every network resource."
  type        = string
}

variable "vpc_cidr" {
  description = "IP range for the whole VPC."
  type        = string
  default     = "10.0.0.0/16"

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "vpc_cidr must be a valid CIDR block, like 10.0.0.0/16."
  }
}

variable "public_subnet_cidr" {
  description = "IP range for the public subnet (can reach the internet)."
  type        = string
  default     = "10.0.1.0/24"

  validation {
    condition     = can(cidrhost(var.public_subnet_cidr, 0))
    error_message = "public_subnet_cidr must be a valid CIDR block, like 10.0.1.0/24."
  }
}

variable "private_subnet_cidr" {
  description = "IP range for the private subnet (no internet route)."
  type        = string
  default     = "10.0.2.0/24"

  validation {
    condition     = can(cidrhost(var.private_subnet_cidr, 0))
    error_message = "private_subnet_cidr must be a valid CIDR block, like 10.0.2.0/24."
  }
}
