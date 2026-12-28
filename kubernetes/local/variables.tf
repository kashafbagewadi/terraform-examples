variable "kubeconfig_path" {
  type        = string
  default     = "~/.kube/config"
  description = "The path of kubeconfig file."
  nullable    = false
}

variable "kube_context" {
  type        = string
  default     = "minikube"
  description = "The name of kube-context"
  nullable    = false
  validation {
    condition     = trimspace(var.kube_context) != ""
    error_message = "kube_context must not be empty."
  }
}

variable "name" {
  type        = string
  default     = "hello-web"
  description = "The name of application."
  nullable    = false
}

variable "secret_value" {
  type        = string
  description = "The value of secret."
  ephemeral   = true
  sensitive   = true
  nullable    = false
}
