variable "name" {
  type        = string
  description = "The name of Kubernetes resources."
  nullable    = false
  validation {
    condition     = can(regex("^[a-z0-9]([-a-z0-9]*[a-z0-9])?$", var.name))
    error_message = "It should be a valid Kubernetes name."
  }

  validation {
    condition     = length(var.name) <= 63
    error_message = "At max 63 characters allowed."
  }
}

variable "image" {
  type        = string
  default     = "nginxinc/nginx-unprivileged:1.30-alpine"
  description = "The name of Docker image along with tag."
  nullable    = false
  validation {
    condition     = can(regex("^[^@:]+(:[0-9]+)?/?[^@:]*:[^@:/]+$", var.image))
    error_message = "The image tag is required."
  }

  validation {
    condition     = !endswith(var.image, ":latest")
    error_message = "The image tag can't be 'latest'."
  }
}

variable "container_port" {
  type        = number
  default     = 8080
  description = "The port of container, for example 8080"
  nullable    = false
  validation {
    condition     = var.container_port >= 1 && var.container_port <= 65535
    error_message = "The container port number should be between 1 to 65535."
  }
}

variable "service_type" {
  type        = string
  default     = "ClusterIP"
  description = "The name of service type (ClusterIP/NodePort/LoadBalancer)."
  nullable    = false
  validation {
    condition     = contains(["ClusterIP", "NodePort", "LoadBalancer"], var.service_type)
    error_message = "The service type must be one of ClusterIP, NodePort, LoadBalancer."
  }
}

variable "service_port" {
  type        = number
  default     = 80
  description = "The service port number."
  nullable    = false
  validation {
    condition     = var.service_port >= 1 && var.service_port <= 65535
    error_message = "The service port number should be between 1 to 65535."
  }
}

variable "replicas" {
  type        = number
  default     = 2
  description = "The number of replicas."
  nullable    = false
  validation {
    condition     = var.replicas >= 1 && var.replicas <= 10
    error_message = "The number of replicas should be between 1 to 10."
  }
}

variable "cpu_request" {
  type        = string
  default     = "100m"
  description = "The size of CPU request, for example 100m, 0.5, 1"
  nullable    = false
  validation {
    condition     = can(regex("^([0-9]+m|[0-9]+([.][0-9]+)?)$", var.cpu_request))
    error_message = "It should be a valid CPU size."
  }
}

variable "cpu_limit" {
  type        = string
  default     = "250m"
  description = "The size of CPU limit, for example 100m, 0.5, 1"
  nullable    = false
  validation {
    condition     = can(regex("^([0-9]+m|[0-9]+([.][0-9]+)?)$", var.cpu_limit))
    error_message = "It should be a valid CPU size."
  }
}

variable "memory_request" {
  type        = string
  default     = "64Mi"
  description = "The size of Memory request, for example 128Mi, 1Gi"
  nullable    = false
  validation {
    condition     = can(regex("^[0-9]+(Ki|Mi|Gi|Ti|K|M|G|T)?$", var.memory_request))
    error_message = "It should be a valid memory size."
  }
}

variable "memory_limit" {
  type        = string
  default     = "128Mi"
  description = "The size of Memory limit, for example 128Mi, 1Gi.."
  nullable    = false
  validation {
    condition     = can(regex("^[0-9]+(Ki|Mi|Gi|Ti|K|M|G|T)?$", var.memory_limit))
    error_message = "It should be a valid memory size."
  }
}

variable "env" {
  type        = map(string)
  default     = {}
  description = "The environment variables with a valid key-value pair."
  nullable    = false
  validation {
    condition     = alltrue([for k, v in var.env : can(regex("^[A-Za-z_][A-Za-z0-9_]*$", k))])
    error_message = "The keys must be valid variable names."
  }
}

variable "secret_value" {
  type        = string
  description = "The value for the secret."
  nullable    = false
  ephemeral   = true
  sensitive   = true
  validation {
    condition     = length(var.secret_value) > 0
    error_message = "The secret value must not be empty."
  }
}

variable "secret_revision" {
  type        = number
  default     = 1
  description = "The revision of secret."
  nullable    = false
  validation {
    condition     = var.secret_revision >= 1
    error_message = "The secret revision is required with at least value = 1."
  }
}

variable "hpa_enabled" {
  type        = bool
  default     = true
  description = "If HPA is enabled? Expected value is either true or false."
  nullable    = false
}

variable "hpa_min_replicas" {
  type        = number
  default     = 2
  nullable    = false
  description = "The minimum number of replicas for HPA."
  validation {
    condition     = var.hpa_min_replicas >= 1
    error_message = "The minimum number of HPA replicas is 1."
  }
}

variable "hpa_max_replicas" {
  type        = number
  default     = 5
  description = "The maximum number of replicas for HPA."
  nullable    = false
  validation {
    condition     = var.hpa_max_replicas >= var.hpa_min_replicas
    error_message = "The maximum number of HPA replicas should be greater than or equal to minimum number of HPA replicas."
  }
}

variable "hpa_cpu_target_percent" {
  type        = number
  default     = 70
  description = "The CPU target percentage of HPA."
  nullable    = false
  validation {
    condition     = var.hpa_cpu_target_percent >= 1 && var.hpa_cpu_target_percent <= 100
    error_message = "The CPU target percentage of HPA should be between 1 to 100."
  }
}

variable "labels" {
  type        = map(string)
  default     = {}
  description = "The labels for Kubernetes objects."
  nullable    = false
}
