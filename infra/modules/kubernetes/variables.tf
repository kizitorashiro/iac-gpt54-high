variable "name_prefix" {
  description = "Prefix used for resource names"
  type        = string
}

variable "cluster_name" {
  description = "EKS cluster name"
  type        = string
}

variable "kubernetes_version" {
  description = "Kubernetes version for EKS"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID"
  type        = string
}

variable "cluster_subnet_ids" {
  description = "Subnet IDs used for EKS control plane"
  type        = list(string)
}

variable "node_subnet_ids" {
  description = "Subnet IDs used for worker nodes"
  type        = list(string)
}

variable "cluster_api_allowed_cidrs" {
  description = "CIDR blocks allowed to access the EKS cluster API endpoint (TCP/443)"
  type        = list(string)
}

variable "gpu_instance_type" {
  description = "Instance type for GPU managed node group"
  type        = string
}

variable "gpu_min_size" {
  description = "Minimum size for GPU managed node group"
  type        = number
}

variable "gpu_desired_size" {
  description = "Desired size for GPU managed node group"
  type        = number
}

variable "gpu_max_size" {
  description = "Maximum size for GPU managed node group"
  type        = number
}

variable "gpu_taint_key" {
  description = "Taint key for GPU nodes"
  type        = string
}

variable "gpu_taint_value" {
  description = "Taint value for GPU nodes"
  type        = string
}

variable "gpu_taint_effect" {
  description = "Taint effect for GPU nodes"
  type        = string
}

variable "tags" {
  description = "Common tags"
  type        = map(string)
  default     = {}
}
