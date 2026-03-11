variable "name_prefix" {
  description = "Prefix used for resource names"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID"
  type        = string
}

variable "bastion_subnet_id" {
  description = "Subnet ID for the bastion instance"
  type        = string
}

variable "cluster_name" {
  description = "EKS cluster name"
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type for the bastion"
  type        = string
}

variable "additional_cluster_admin_principal_arns" {
  description = "Additional IAM principal ARNs to grant EKS cluster-admin access"
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Common tags"
  type        = map(string)
  default     = {}
}
