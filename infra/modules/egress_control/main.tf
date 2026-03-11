resource "aws_eip" "nat" {
  domain = "vpc"

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-nat-eip"
  })
}

resource "aws_nat_gateway" "this" {
  allocation_id = aws_eip.nat.id
  subnet_id     = var.public_nat_subnet_id

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-nat"
  })
}

resource "aws_networkfirewall_rule_group" "allowlist" {
  capacity = 100
  name     = "${var.name_prefix}-allowlist-rg-v2"
  type     = "STATEFUL"

  lifecycle {
    create_before_destroy = true
  }

  rule_group {
    stateful_rule_options {
      rule_order = "STRICT_ORDER"
    }

    rules_source {
      rules_source_list {
        generated_rules_type = "ALLOWLIST"
        target_types = [
          "HTTP_HOST",
          "TLS_SNI",
        ]
        targets = var.allowed_fqdns
      }
    }
  }

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-allowlist-rg"
  })
}

resource "aws_networkfirewall_firewall_policy" "this" {
  name = "${var.name_prefix}-fw-policy-v2"

  lifecycle {
    create_before_destroy = true
  }

  firewall_policy {
    stateless_default_actions          = ["aws:forward_to_sfe"]
    stateless_fragment_default_actions = ["aws:forward_to_sfe"]
    # Enforce default deny for stateful traffic when no allowlist rule matches.
    stateful_default_actions = ["aws:drop_established"]

    stateful_engine_options {
      rule_order = "STRICT_ORDER"
    }

    stateful_rule_group_reference {
      resource_arn = aws_networkfirewall_rule_group.allowlist.arn
      priority     = 1
    }
  }

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-fw-policy"
  })
}

resource "aws_networkfirewall_firewall" "this" {
  name                = "${var.name_prefix}-egress-fw"
  firewall_policy_arn = aws_networkfirewall_firewall_policy.this.arn
  vpc_id              = var.vpc_id

  subnet_mapping {
    subnet_id = var.firewall_subnet_id
  }

  delete_protection                 = false
  firewall_policy_change_protection = false
  subnet_change_protection          = false

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-egress-fw"
  })
}

locals {
  firewall_endpoint_ids_by_az = {
    for sync_state in aws_networkfirewall_firewall.this.firewall_status[0].sync_states :
    sync_state.availability_zone => sync_state.attachment[0].endpoint_id
  }
}

resource "aws_route_table" "firewall" {
  vpc_id = var.vpc_id

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-firewall-rt"
  })
}

resource "aws_route" "firewall_default" {
  route_table_id         = aws_route_table.firewall.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.this.id
}

resource "aws_route_table_association" "firewall" {
  subnet_id      = var.firewall_subnet_id
  route_table_id = aws_route_table.firewall.id
}

resource "aws_route" "private_default" {
  count = length(var.private_route_table_ids)

  route_table_id         = var.private_route_table_ids[count.index]
  destination_cidr_block = "0.0.0.0/0"
  vpc_endpoint_id        = local.firewall_endpoint_ids_by_az[var.firewall_subnet_az]
}

resource "aws_route" "public_to_private_via_firewall" {
  count = length(var.private_subnet_cidrs)

  route_table_id         = var.public_route_table_id
  destination_cidr_block = var.private_subnet_cidrs[count.index]
  vpc_endpoint_id        = local.firewall_endpoint_ids_by_az[var.firewall_subnet_az]
}
