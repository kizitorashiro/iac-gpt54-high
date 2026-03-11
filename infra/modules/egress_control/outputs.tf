output "nat_gateway_id" {
  description = "NAT gateway ID"
  value       = aws_nat_gateway.this.id
}

output "firewall_arn" {
  description = "Network Firewall ARN"
  value       = aws_networkfirewall_firewall.this.arn
}

output "firewall_rule_group_arn" {
  description = "Network Firewall rule group ARN"
  value       = aws_networkfirewall_rule_group.allowlist.arn
}

output "firewall_policy_arn" {
  description = "Network Firewall policy ARN"
  value       = aws_networkfirewall_firewall_policy.this.arn
}

output "firewall_endpoint_id" {
  description = "Firewall endpoint ID used by private route tables"
  value       = local.firewall_endpoint_ids_by_az[var.firewall_subnet_az]
}

output "firewall_route_table_id" {
  description = "Route table ID associated with the firewall subnet"
  value       = aws_route_table.firewall.id
}
