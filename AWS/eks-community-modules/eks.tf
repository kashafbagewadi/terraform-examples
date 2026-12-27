module "eks" {
  source                                   = "terraform-aws-modules/eks/aws"
  version                                  = "21.31.0"
  name                                     = var.name
  kubernetes_version                       = var.kubernetes_version
  vpc_id                                   = module.vpc.vpc_id
  subnet_ids                               = module.vpc.private_subnets
  endpoint_public_access                   = true
  endpoint_private_access                  = true
  endpoint_public_access_cidrs             = var.public_access_cidrs
  authentication_mode                      = "API"
  enable_cluster_creator_admin_permissions = true
  upgrade_policy                           = { support_type = "STANDARD" }
  enabled_log_types                        = var.enabled_cluster_log_types
  addons = {
    coredns    = {}
    kube-proxy = {}
    vpc-cni    = { before_compute = true }
  }
  eks_managed_node_groups = {
    nodes = {
      instance_types = var.node_instance_types
      min_size       = var.node_min_size
      desired_size   = var.node_desired_size
      max_size       = var.node_max_size
    }
  }
  tags = var.tags
}
