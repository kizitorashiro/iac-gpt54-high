module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 5.0"

  name = "${var.name_prefix}-vpc"
  cidr = var.vpc_cidr
  azs  = var.azs

  private_subnets = [
    var.private_app_a_cidr,
    var.private_app_b_cidr,
  ]

  public_subnets = [
    var.public_nat_a_cidr,
  ]

  enable_nat_gateway = false
  create_igw         = true

  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = var.tags
}

resource "aws_subnet" "private_endpoint_a" {
  vpc_id                  = module.vpc.vpc_id
  availability_zone       = var.azs[0]
  cidr_block              = var.private_endpoint_a_cidr
  map_public_ip_on_launch = false

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-private-endpoint-a"
  })
}

resource "aws_subnet" "firewall_a" {
  vpc_id                  = module.vpc.vpc_id
  availability_zone       = var.azs[0]
  cidr_block              = var.firewall_a_cidr
  map_public_ip_on_launch = false

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-firewall-a"
  })
}

resource "aws_route_table" "private_endpoint_a" {
  vpc_id = module.vpc.vpc_id

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-private-endpoint-a-rt"
  })
}

resource "aws_route_table_association" "private_endpoint_a" {
  subnet_id      = aws_subnet.private_endpoint_a.id
  route_table_id = aws_route_table.private_endpoint_a.id
}

resource "aws_security_group" "vpce" {
  name        = "${var.name_prefix}-vpce-sg"
  description = "Security group for interface VPC endpoints"
  vpc_id      = module.vpc.vpc_id

  ingress {
    description = "Allow HTTPS from VPC"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  egress {
    description = "Allow all outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-vpce-sg"
  })
}

locals {
  interface_endpoints = toset([
    "eks",
    "ssm",
    "ssmmessages",
    "ec2messages",
    "ecr.api",
    "ecr.dkr",
    "logs",
    "sts",
  ])
}

resource "aws_vpc_endpoint" "interface" {
  for_each = local.interface_endpoints

  vpc_id              = module.vpc.vpc_id
  service_name        = "com.amazonaws.${var.region}.${each.value}"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = [aws_subnet.private_endpoint_a.id]
  security_group_ids  = [aws_security_group.vpce.id]
  private_dns_enabled = true

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-${replace(each.value, ".", "-")}-vpce"
  })
}

resource "aws_vpc_endpoint" "s3" {
  vpc_id            = module.vpc.vpc_id
  service_name      = "com.amazonaws.${var.region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids = concat(
    module.vpc.private_route_table_ids,
    [aws_route_table.private_endpoint_a.id],
  )

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-s3-vpce"
  })
}
