output "cluster_name" {
  value       = aws_eks_cluster.this.name
  description = "The name of EKS cluster."
}

output "cluster_endpoint" {
  value       = aws_eks_cluster.this.endpoint
  description = "The endpoint of EKS cluster."
}

output "cluster_certificate_authority_data" {
  value       = aws_eks_cluster.this.certificate_authority[0].data
  description = "The CA certificate of EKS cluster."
}

output "update_kubeconfig_command" {
  value       = "aws eks update-kubeconfig --region ${var.region} --name ${aws_eks_cluster.this.name}"
  description = "The command to update kube-config."
}

output "vpc_id" {
  value       = module.vpc.vpc_id
  description = "The VPC ID of EKS cluster."
}

output "private_subnet_ids" {
  value       = module.vpc.private_subnet_ids
  description = "The Private Subnet IDs of EKS cluster."
}
