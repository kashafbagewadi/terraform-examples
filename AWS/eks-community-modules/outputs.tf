output "cluster_name" {
  value       = module.eks.cluster_name
  description = "The name of EKS cluster."
}

output "cluster_endpoint" {
  value       = module.eks.cluster_endpoint
  description = "The endpoint of EKS cluster."
}

output "cluster_certificate_authority_data" {
  value       = module.eks.cluster_certificate_authority_data
  description = "The CA certificate of EKS cluster."
}

output "update_kubeconfig_command" {
  value       = "aws eks update-kubeconfig --region ${var.region} --name ${module.eks.cluster_name}"
  description = "The command to update kube-config."
}

output "vpc_id" {
  value       = module.vpc.vpc_id
  description = "The VPC ID of EKS cluster."
}

output "private_subnet_ids" {
  value       = module.vpc.private_subnets
  description = "The Private Subnet IDs of EKS cluster."
}
