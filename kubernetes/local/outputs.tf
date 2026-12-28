output "namespace" {
  value       = module.web_app.namespace
  description = "The Kubernetes Namespace."
}

output "service_name" {
  value       = module.web_app.service_name
  description = "The name of Service."
}

output "port_forward_command" {
  value       = "kubectl --context ${var.kube_context} -n ${module.web_app.namespace} port-forward svc/${module.web_app.service_name} 8080:${module.web_app.service_port}"
  description = "The port_forward command"
}
