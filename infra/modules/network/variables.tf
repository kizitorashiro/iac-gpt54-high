variable "name_prefix" {
  description = "Prefix used for resource names"
  type        = string
}

variable "region" {
  description = "AWS region"
  type        = string
}

variable "azs" {
  description = "Availability zones for the VPC"
  type        = list(string)

  validation {
    condition     = length(var.azs) >= 2
    error_message = "At least two AZs are required for EKS subnet requirements."
  }
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
}

variable "private_app_a_cidr" {
  description = "CIDR block for the private app subnet in AZ-a"
  type        = string
}

variable "private_app_b_cidr" {
  description = "CIDR block for the private app subnet in AZ-b"
  type        = string
}

variable "private_endpoint_a_cidr" {
  description = "CIDR block for the VPC endpoint subnet"
  type        = string
}

variable "firewall_a_cidr" {
  description = "CIDR block for the firewall subnet"
  type        = string
}

variable "public_nat_a_cidr" {
  description = "CIDR block for the public NAT subnet"
  type        = string
}

variable "tags" {
  description = "Common tags"
  type        = map(string)
  default     = {}
}
