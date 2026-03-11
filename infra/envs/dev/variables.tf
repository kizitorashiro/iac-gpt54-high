variable "region" {
  description = "AWS region"
  type        = string
}

variable "azs" {
  description = "Availability zones"
  type        = list(string)
}

variable "vpc_cidr" {
  description = "VPC CIDR"
  type        = string
}

variable "private_app_a_cidr" {
  description = "Private app subnet CIDR in AZ-a"
  type        = string
}

variable "private_app_b_cidr" {
  description = "Private app subnet CIDR in AZ-b"
  type        = string
}

variable "private_endpoint_a_cidr" {
  description = "Private endpoint subnet CIDR"
  type        = string
}

variable "firewall_a_cidr" {
  description = "Firewall subnet CIDR"
  type        = string
}

variable "public_nat_a_cidr" {
  description = "Public NAT subnet CIDR"
  type        = string
}

variable "cluster_name" {
  description = "EKS cluster name"
  type        = string
}

variable "kubernetes_version" {
  description = "Kubernetes version"
  type        = string
}

variable "gpu_instance_type" {
  description = "GPU instance type"
  type        = string
}

variable "gpu_min_size" {
  description = "GPU node group min size"
  type        = number
}

variable "gpu_desired_size" {
  description = "GPU node group desired size"
  type        = number
}

variable "gpu_max_size" {
  description = "GPU node group max size"
  type        = number
}

variable "gpu_taint_key" {
  description = "GPU taint key"
  type        = string
}

variable "gpu_taint_value" {
  description = "GPU taint value"
  type        = string
}

variable "gpu_taint_effect" {
  description = "GPU taint effect"
  type        = string
}

variable "allowed_fqdns" {
  description = "Allowed outbound FQDNs"
  type        = list(string)
}

variable "bastion_instance_type" {
  description = "EC2 instance type for bastion"
  type        = string
}

variable "additional_cluster_admin_principal_arns" {
  description = "Additional IAM principal ARNs to grant EKS cluster-admin access"
  type        = list(string)
  default     = []
}
