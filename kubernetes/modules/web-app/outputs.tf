output "namespace" {
  value       = kubernetes_namespace_v1.this.metadata[0].name
  description = "The Kubernetes Namespace."
}

output "deployment_name" {
  value       = kubernetes_deployment_v1.this.metadata[0].name
  description = "The name of Deployment."
}

output "service_name" {
  value       = kubernetes_service_v1.this.metadata[0].name
  description = "The name of Service."
}

output "service_port" {
  value       = var.service_port
  description = "The port number of Service."
}

output "service_type" {
  value       = var.service_type
  description = "The type of Service."
}

output "hpa_name" {
  value       = one(kubernetes_horizontal_pod_autoscaler_v2.this[*].metadata[0].name)
  description = "The name of Horizontal Pod Autoscaler"
}
