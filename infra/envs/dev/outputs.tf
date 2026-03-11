output "vpc_id" {
  description = "VPC ID"
  value       = module.network.vpc_id
}

output "cluster_name" {
  description = "EKS cluster name"
  value       = module.kubernetes.cluster_name
}

output "cluster_endpoint" {
  description = "EKS cluster endpoint"
  value       = module.kubernetes.cluster_endpoint
}

output "gpu_nodegroup_name" {
  description = "GPU managed node group name"
  value       = module.kubernetes.gpu_nodegroup_name
}

output "bastion_instance_id" {
  description = "Bastion instance ID"
  value       = module.operations.bastion_instance_id
}
