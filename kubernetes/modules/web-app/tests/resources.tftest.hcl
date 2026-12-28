# Tests for the Kubernetes objects the module creates.
# Run with: terraform test
# The Kubernetes provider is mocked, so no cluster is needed and nothing is created.
#
# Secret values are write-only, so a plan never shows them. These tests check
# the secret's name, namespace and revision instead.

mock_provider "kubernetes" {}

variables {
  name         = "web"
  secret_value = "s3cret"
}

# ---------------------------------------------------------------- namespace

run "namespace_is_named_after_the_app" {
  command = plan

  assert {
    condition     = kubernetes_namespace_v1.this.metadata[0].name == "web"
    error_message = "The namespace should be named after the app"
  }
}

# ---------------------------------------------------------------- labels

run "objects_carry_the_standard_labels_and_the_callers_labels" {
  command = plan
  variables {
    labels = { team = "platform" }
  }

  assert {
    condition = alltrue([
      for l in [
        kubernetes_namespace_v1.this.metadata[0].labels,
        kubernetes_config_map_v1.this.metadata[0].labels,
        kubernetes_secret_v1.this.metadata[0].labels,
      ] :
      l["app.kubernetes.io/name"] == "web" && l["app.kubernetes.io/managed-by"] == "terraform" && l["team"] == "platform"
    ])
    error_message = "Every object should carry the standard labels and the caller's labels"
  }
}

run "callers_labels_cannot_override_the_app_name_label" {
  command = plan
  variables {
    labels = { "app.kubernetes.io/name" = "hijacked", "app.kubernetes.io/managed-by" = "someone-else" }
  }

  assert {
    condition     = kubernetes_namespace_v1.this.metadata[0].labels["app.kubernetes.io/name"] == "web" && kubernetes_namespace_v1.this.metadata[0].labels["app.kubernetes.io/managed-by"] == "terraform"
    error_message = "The module's own labels must win over the caller's labels"
  }
}

# ---------------------------------------------------------------- config map

run "config_map_holds_the_environment_variables" {
  command = plan
  variables {
    env = { APP_MODE = "prod", LOG_LEVEL = "info" }
  }

  assert {
    condition     = kubernetes_config_map_v1.this.metadata[0].name == "web-config" && kubernetes_config_map_v1.this.metadata[0].namespace == "web"
    error_message = "The config map should be named <name>-config and live in the app's namespace"
  }

  assert {
    condition     = kubernetes_config_map_v1.this.data == tomap({ APP_MODE = "prod", LOG_LEVEL = "info" })
    error_message = "env should become the config map's data"
  }
}

run "config_map_is_empty_without_env" {
  command = plan

  assert {
    condition     = length(kubernetes_config_map_v1.this.data) == 0
    error_message = "With no env, the config map should be empty"
  }
}

# ---------------------------------------------------------------- secret

run "secret_is_named_and_placed_in_the_namespace" {
  command = plan

  assert {
    condition     = kubernetes_secret_v1.this.metadata[0].name == "web-secret" && kubernetes_secret_v1.this.metadata[0].namespace == "web"
    error_message = "The secret should be named <name>-secret and live in the app's namespace"
  }
}

run "secret_revision_defaults_to_one_and_is_passed_through" {
  command = plan

  assert {
    condition     = kubernetes_secret_v1.this.data_wo_revision == 1
    error_message = "The default secret revision should be 1"
  }
}

run "secret_revision_is_passed_through" {
  command = plan
  variables {
    secret_revision = 4
  }

  assert {
    condition     = kubernetes_secret_v1.this.data_wo_revision == 4
    error_message = "secret_revision should reach data_wo_revision, because that is how a rotated secret is applied"
  }
}

# ---------------------------------------------------------------- deployment

run "deployment_selector_uses_only_the_app_name_label" {
  command = plan
  variables {
    labels = { team = "platform" }
  }

  assert {
    condition     = kubernetes_deployment_v1.this.spec[0].selector[0].match_labels == tomap({ "app.kubernetes.io/name" = "web" })
    error_message = "The selector must use only the app-name label: it cannot change after creation"
  }

  assert {
    condition     = kubernetes_deployment_v1.this.spec[0].template[0].metadata[0].labels["app.kubernetes.io/name"] == "web" && kubernetes_deployment_v1.this.spec[0].template[0].metadata[0].labels["team"] == "platform"
    error_message = "The pod template must carry the selector label and the caller's labels"
  }
}

run "deployment_runs_the_image_on_the_container_port" {
  command = plan
  variables {
    image          = "nginxinc/nginx-unprivileged:1.31-alpine"
    container_port = 9090
  }

  assert {
    condition     = kubernetes_deployment_v1.this.spec[0].template[0].spec[0].container[0].image == "nginxinc/nginx-unprivileged:1.31-alpine"
    error_message = "The container should run var.image"
  }

  assert {
    condition     = kubernetes_deployment_v1.this.spec[0].template[0].spec[0].container[0].port[0].container_port == 9090 && kubernetes_deployment_v1.this.spec[0].template[0].spec[0].container[0].port[0].name == "http"
    error_message = "The container should expose var.container_port under the name http"
  }
}

run "deployment_sets_requests_and_limits" {
  command = plan
  variables {
    cpu_request    = "200m"
    cpu_limit      = "500m"
    memory_request = "128Mi"
    memory_limit   = "256Mi"
  }

  assert {
    condition     = kubernetes_deployment_v1.this.spec[0].template[0].spec[0].container[0].resources[0].requests == tomap({ cpu = "200m", memory = "128Mi" })
    error_message = "Requests should be keyed cpu and memory"
  }

  assert {
    condition     = kubernetes_deployment_v1.this.spec[0].template[0].spec[0].container[0].resources[0].limits == tomap({ cpu = "500m", memory = "256Mi" })
    error_message = "Limits should be keyed cpu and memory"
  }
}

run "deployment_reads_config_and_secret_from_the_module_objects" {
  command = plan

  assert {
    condition     = tolist(kubernetes_deployment_v1.this.spec[0].template[0].spec[0].container[0].env_from)[0].config_map_ref[0].name == "web-config"
    error_message = "The container should load its environment from the config map"
  }

  assert {
    condition     = one([for e in kubernetes_deployment_v1.this.spec[0].template[0].spec[0].container[0].env : e.value_from[0].secret_key_ref[0].name if e.name == "APP_SECRET"]) == "web-secret"
    error_message = "APP_SECRET should come from the module's secret"
  }

  assert {
    condition     = one([for e in kubernetes_deployment_v1.this.spec[0].template[0].spec[0].container[0].env : e.value_from[0].secret_key_ref[0].key if e.name == "APP_SECRET"]) == "value"
    error_message = "APP_SECRET should read the key the secret stores its value under, which is value"
  }
}

run "deployment_probes_use_the_named_port" {
  command = plan

  assert {
    condition     = kubernetes_deployment_v1.this.spec[0].template[0].spec[0].container[0].readiness_probe[0].http_get[0].port == "http" && kubernetes_deployment_v1.this.spec[0].template[0].spec[0].container[0].liveness_probe[0].http_get[0].port == "http"
    error_message = "Both probes should use the named port, so changing container_port keeps them correct"
  }
}

run "deployment_runs_as_non_root_without_extra_privileges" {
  command = plan

  assert {
    condition     = kubernetes_deployment_v1.this.spec[0].template[0].spec[0].security_context[0].run_as_non_root == true
    error_message = "The pod should be forced to run as non-root"
  }

  assert {
    condition     = kubernetes_deployment_v1.this.spec[0].template[0].spec[0].container[0].security_context[0].run_as_non_root == true
    error_message = "The container must also set run_as_non_root: the provider sends false when it is unset, and a container setting overrides the pod's"
  }

  assert {
    condition     = kubernetes_deployment_v1.this.spec[0].template[0].spec[0].container[0].security_context[0].allow_privilege_escalation == false
    error_message = "Privilege escalation should be off"
  }

  assert {
    condition     = toset(kubernetes_deployment_v1.this.spec[0].template[0].spec[0].container[0].security_context[0].capabilities[0].drop) == toset(["ALL"])
    error_message = "All Linux capabilities should be dropped"
  }
}

run "deployment_waits_for_the_rollout" {
  command = plan

  assert {
    condition     = kubernetes_deployment_v1.this.wait_for_rollout == true
    error_message = "apply should wait for the rollout, so a broken image fails loudly"
  }
}

run "replicas_are_set_by_terraform_when_the_autoscaler_is_off" {
  command = plan
  variables {
    hpa_enabled = false
    replicas    = 3
  }

  assert {
    condition     = kubernetes_deployment_v1.this.spec[0].replicas == "3"
    error_message = "Without the autoscaler, replicas should come from var.replicas"
  }
}

# ---------------------------------------------------------------- service

run "service_selects_the_deployments_pods" {
  command = plan
  variables {
    labels = { team = "platform" }
  }

  assert {
    condition     = kubernetes_service_v1.this.spec[0].selector == kubernetes_deployment_v1.this.spec[0].selector[0].match_labels
    error_message = "The service selector must equal the deployment selector, or it finds no pods"
  }

  assert {
    condition     = kubernetes_service_v1.this.metadata[0].name == "web" && kubernetes_service_v1.this.metadata[0].namespace == "web"
    error_message = "The service should be named after the app and live in its namespace"
  }
}

run "service_defaults_to_cluster_ip_on_port_80" {
  command = plan

  assert {
    condition     = kubernetes_service_v1.this.spec[0].type == "ClusterIP" && kubernetes_service_v1.this.spec[0].port[0].port == 80
    error_message = "The service should default to ClusterIP on port 80"
  }
}

run "service_uses_the_requested_type_and_port" {
  command = plan
  variables {
    service_type = "NodePort"
    service_port = 8081
  }

  assert {
    condition     = kubernetes_service_v1.this.spec[0].type == "NodePort" && kubernetes_service_v1.this.spec[0].port[0].port == 8081
    error_message = "service_type and service_port should be passed through"
  }
}

run "service_targets_the_named_container_port" {
  command = plan
  variables {
    container_port = 9090
  }

  assert {
    condition     = kubernetes_service_v1.this.spec[0].port[0].target_port == "http" && kubernetes_service_v1.this.spec[0].port[0].name == "http"
    error_message = "The service should target the named port, so container_port can change without breaking it"
  }
}

# ---------------------------------------------------------------- autoscaler

run "autoscaler_scales_the_deployment_on_cpu" {
  command = plan
  variables {
    hpa_min_replicas       = 2
    hpa_max_replicas       = 6
    hpa_cpu_target_percent = 60
  }

  assert {
    condition     = length(kubernetes_horizontal_pod_autoscaler_v2.this) == 1
    error_message = "The autoscaler should exist when hpa_enabled is true"
  }

  assert {
    condition     = kubernetes_horizontal_pod_autoscaler_v2.this[0].spec[0].min_replicas == 2 && kubernetes_horizontal_pod_autoscaler_v2.this[0].spec[0].max_replicas == 6
    error_message = "The replica bounds should come from hpa_min_replicas and hpa_max_replicas"
  }

  assert {
    condition = (
      kubernetes_horizontal_pod_autoscaler_v2.this[0].spec[0].scale_target_ref[0].kind == "Deployment"
      && kubernetes_horizontal_pod_autoscaler_v2.this[0].spec[0].scale_target_ref[0].api_version == "apps/v1"
      && kubernetes_horizontal_pod_autoscaler_v2.this[0].spec[0].scale_target_ref[0].name == "web"
    )
    error_message = "The autoscaler should target the web Deployment"
  }

  assert {
    condition = (
      one(kubernetes_horizontal_pod_autoscaler_v2.this[0].spec[0].metric).type == "Resource"
      && one(kubernetes_horizontal_pod_autoscaler_v2.this[0].spec[0].metric).resource[0].name == "cpu"
      && one(kubernetes_horizontal_pod_autoscaler_v2.this[0].spec[0].metric).resource[0].target[0].type == "Utilization"
      && one(kubernetes_horizontal_pod_autoscaler_v2.this[0].spec[0].metric).resource[0].target[0].average_utilization == 60
    )
    error_message = "The metric should be a Resource metric on cpu with a Utilization target of hpa_cpu_target_percent"
  }
}

run "autoscaler_is_absent_when_disabled" {
  command = plan
  variables {
    hpa_enabled = false
  }

  assert {
    condition     = length(kubernetes_horizontal_pod_autoscaler_v2.this) == 0
    error_message = "No autoscaler should exist when hpa_enabled is false"
  }
}

# ---------------------------------------------------------------- outputs

run "outputs_describe_where_the_app_lives" {
  command = plan
  variables {
    service_type = "NodePort"
    service_port = 8081
  }

  assert {
    condition     = output.namespace == "web" && output.deployment_name == "web" && output.service_name == "web"
    error_message = "namespace, deployment_name and service_name should all be the app name"
  }

  assert {
    condition     = output.service_port == 8081 && output.service_type == "NodePort"
    error_message = "service_port and service_type should reflect the inputs"
  }

  assert {
    condition     = output.hpa_name == "web"
    error_message = "hpa_name should be the autoscaler's name when it is enabled"
  }
}

run "hpa_name_output_is_null_when_the_autoscaler_is_off" {
  command = plan
  variables {
    hpa_enabled = false
  }

  assert {
    condition     = output.hpa_name == null
    error_message = "hpa_name should be null, not an error, when there is no autoscaler"
  }
}
