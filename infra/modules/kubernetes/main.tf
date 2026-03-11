module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 20.0"

  cluster_name    = var.cluster_name
  cluster_version = var.kubernetes_version

  vpc_id     = var.vpc_id
  subnet_ids = var.cluster_subnet_ids

  cluster_endpoint_private_access = true
  cluster_endpoint_public_access  = false
  cluster_enabled_log_types       = []
  create_cloudwatch_log_group     = false

  cluster_security_group_additional_rules = {
    ingress_vpc_api = {
      description = "Allow EKS API access from VPC private resources (including bastion)"
      protocol    = "tcp"
      from_port   = 443
      to_port     = 443
      type        = "ingress"
      cidr_blocks = var.cluster_api_allowed_cidrs
    }
  }

  authentication_mode                      = "API"
  enable_cluster_creator_admin_permissions = false

  cluster_compute_config = {
    enabled    = true
    node_pools = ["system", "general-purpose"]
  }

  eks_managed_node_groups = {
    gpu = {
      name            = "gpu"
      use_name_prefix = false
      subnet_ids      = var.node_subnet_ids
      ami_type        = "AL2_x86_64_GPU"
      instance_types  = [var.gpu_instance_type]

      min_size     = var.gpu_min_size
      desired_size = var.gpu_desired_size
      max_size     = var.gpu_max_size

      labels = {
        "workload-type" = "gpu"
      }

      taints = {
        gpu = {
          key    = var.gpu_taint_key
          value  = var.gpu_taint_value
          effect = var.gpu_taint_effect
        }
      }

      capacity_type            = "ON_DEMAND"
      disk_size                = 100
      iam_role_use_name_prefix = false
      iam_role_name            = "${var.name_prefix}-gpu-node-role"

      metadata_options = {
        http_endpoint = "enabled"
        http_tokens   = "required"
      }
    }
  }

  tags = var.tags
}
