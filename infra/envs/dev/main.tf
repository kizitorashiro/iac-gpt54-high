terraform {
  required_version = ">= 1.8.0, < 2.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  backend "s3" {}
}

provider "aws" {
  region = var.region

  default_tags {
    tags = local.common_tags
  }
}

locals {
  system_name = "internal-k8s-poc"
  env         = "dev"
  name_prefix = "${local.system_name}-${local.env}"

  common_tags = {
    Environment = local.env
    Project     = "iac-agent-trial"
    System      = local.system_name
    ManagedBy   = "terraform"
  }
}

module "network" {
  source = "../../modules/network"

  name_prefix             = local.name_prefix
  region                  = var.region
  azs                     = var.azs
  vpc_cidr                = var.vpc_cidr
  private_app_a_cidr      = var.private_app_a_cidr
  private_app_b_cidr      = var.private_app_b_cidr
  private_endpoint_a_cidr = var.private_endpoint_a_cidr
  firewall_a_cidr         = var.firewall_a_cidr
  public_nat_a_cidr       = var.public_nat_a_cidr
  tags                    = local.common_tags
}

module "egress_control" {
  source = "../../modules/egress_control"

  name_prefix             = local.name_prefix
  vpc_id                  = module.network.vpc_id
  private_route_table_ids = module.network.private_route_table_ids
  private_subnet_cidrs = [
    var.private_app_a_cidr,
    var.private_app_b_cidr,
  ]
  firewall_subnet_id    = module.network.firewall_subnet_id
  firewall_subnet_az    = var.azs[0]
  public_nat_subnet_id  = module.network.public_nat_subnet_id
  public_route_table_id = module.network.public_route_table_id
  igw_id                = module.network.igw_id
  allowed_fqdns         = var.allowed_fqdns
  tags                  = local.common_tags
}

module "kubernetes" {
  source = "../../modules/kubernetes"

  name_prefix        = local.name_prefix
  cluster_name       = var.cluster_name
  kubernetes_version = var.kubernetes_version
  vpc_id             = module.network.vpc_id

  cluster_subnet_ids = [
    module.network.private_app_a_subnet_id,
    module.network.private_app_b_subnet_id,
  ]

  node_subnet_ids = [
    module.network.private_app_a_subnet_id,
  ]

  cluster_api_allowed_cidrs = [
    var.vpc_cidr,
  ]

  gpu_instance_type = var.gpu_instance_type
  gpu_min_size      = var.gpu_min_size
  gpu_desired_size  = var.gpu_desired_size
  gpu_max_size      = var.gpu_max_size

  gpu_taint_key    = var.gpu_taint_key
  gpu_taint_value  = var.gpu_taint_value
  gpu_taint_effect = var.gpu_taint_effect

  tags = local.common_tags
}

module "operations" {
  source = "../../modules/operations"

  name_prefix                             = local.name_prefix
  vpc_id                                  = module.network.vpc_id
  bastion_subnet_id                       = module.network.private_app_a_subnet_id
  cluster_name                            = module.kubernetes.cluster_name
  instance_type                           = var.bastion_instance_type
  additional_cluster_admin_principal_arns = var.additional_cluster_admin_principal_arns
  tags                                    = local.common_tags
}
