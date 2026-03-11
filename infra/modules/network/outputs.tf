output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}

output "private_subnet_ids" {
  description = "Private application subnet IDs"
  value       = module.vpc.private_subnets
}

output "private_app_a_subnet_id" {
  description = "Private app subnet ID in AZ-a"
  value       = module.vpc.private_subnets[0]
}

output "private_app_b_subnet_id" {
  description = "Private app subnet ID in AZ-b"
  value       = module.vpc.private_subnets[1]
}

output "endpoint_subnet_id" {
  description = "Endpoint subnet ID"
  value       = aws_subnet.private_endpoint_a.id
}

output "firewall_subnet_id" {
  description = "Firewall subnet ID"
  value       = aws_subnet.firewall_a.id
}

output "public_nat_subnet_id" {
  description = "Public NAT subnet ID"
  value       = module.vpc.public_subnets[0]
}

output "private_route_table_ids" {
  description = "Private route table IDs"
  value       = module.vpc.private_route_table_ids
}

output "public_route_table_id" {
  description = "Public route table ID"
  value       = module.vpc.public_route_table_ids[0]
}

output "igw_id" {
  description = "Internet Gateway ID"
  value       = module.vpc.igw_id
}

output "vpc_endpoint_ids" {
  description = "VPC endpoint IDs"
  value = {
    interface = { for k, v in aws_vpc_endpoint.interface : k => v.id }
    s3        = aws_vpc_endpoint.s3.id
  }
}
