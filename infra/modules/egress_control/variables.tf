variable "name_prefix" {
  description = "Prefix used for resource names"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID"
  type        = string
}

variable "private_route_table_ids" {
  description = "Private route table IDs that should send egress through the firewall"
  type        = list(string)
}

variable "private_subnet_cidrs" {
  description = "Private subnet CIDRs that should return traffic via firewall from public NAT route table"
  type        = list(string)
}

variable "firewall_subnet_id" {
  description = "Subnet ID for Network Firewall endpoint"
  type        = string
}

variable "firewall_subnet_az" {
  description = "Availability zone where the firewall subnet is placed"
  type        = string
}

variable "public_nat_subnet_id" {
  description = "Public subnet ID for NAT Gateway"
  type        = string
}

variable "public_route_table_id" {
  description = "Public route table ID used by NAT subnet"
  type        = string
}

variable "igw_id" {
  description = "Internet Gateway ID"
  type        = string
}

variable "allowed_fqdns" {
  description = "Allowed FQDNs for outbound internet traffic"
  type        = list(string)
}

variable "tags" {
  description = "Common tags"
  type        = map(string)
  default     = {}
}
