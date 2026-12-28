# Tests for the input validation rules in variables.tf.
# Run with: terraform test
# The Kubernetes provider is mocked, so no cluster is needed and nothing is created.

mock_provider "kubernetes" {}

variables {
  name         = "web"
  secret_value = "s3cret"
}

# ---------------------------------------------------------------- accepted values

run "valid_defaults" {
  command = plan

  assert {
    condition     = var.replicas == 2 && var.container_port == 8080 && var.service_type == "ClusterIP"
    error_message = "Defaults should be 2 replicas, port 8080 and a ClusterIP service"
  }
}

run "valid_custom_values" {
  command = plan
  variables {
    name                   = "my-app-1"
    image                  = "registry.example.com:5000/team/app:v1.2.3"
    container_port         = 3000
    service_type           = "LoadBalancer"
    service_port           = 443
    replicas               = 10
    cpu_request            = "0.5"
    cpu_limit              = "2"
    memory_request         = "512"
    memory_limit           = "1Gi"
    env                    = { APP_MODE = "prod", _PRIVATE = "x" }
    secret_revision        = 3
    hpa_min_replicas       = 3
    hpa_max_replicas       = 3
    hpa_cpu_target_percent = 100
    labels                 = { team = "platform" }
  }

  assert {
    condition     = var.replicas == 10
    error_message = "Custom values should be accepted"
  }
}

# ---------------------------------------------------------------- name

run "name_empty" {
  command = plan
  variables {
    name = ""
  }
  expect_failures = [var.name]
}

run "name_uppercase" {
  command = plan
  variables {
    name = "Web"
  }
  expect_failures = [var.name]
}

run "name_starts_with_hyphen" {
  command = plan
  variables {
    name = "-web"
  }
  expect_failures = [var.name]
}

run "name_ends_with_hyphen" {
  command = plan
  variables {
    name = "web-"
  }
  expect_failures = [var.name]
}

run "name_with_underscore" {
  command = plan
  variables {
    name = "my_app"
  }
  expect_failures = [var.name]
}

run "name_too_long" {
  command = plan
  variables {
    name = "a2345678901234567890123456789012345678901234567890123456789012345"
  }
  expect_failures = [var.name]
}

run "name_with_dot" {
  command = plan
  variables {
    name = "my.app"
  }
  expect_failures = [var.name]
}

# ---------------------------------------------------------------- image

run "image_without_tag" {
  command = plan
  variables {
    image = "nginx"
  }
  expect_failures = [var.image]
}

run "image_tag_latest" {
  command = plan
  variables {
    image = "nginx:latest"
  }
  expect_failures = [var.image]
}

run "image_with_empty_tag" {
  command = plan
  variables {
    image = "nginx:"
  }
  expect_failures = [var.image]
}

run "image_registry_port_but_no_tag" {
  command = plan
  variables {
    image = "localhost:5000/app"
  }
  expect_failures = [var.image]
}

run "image_by_digest" {
  command = plan
  variables {
    image = "nginx@sha256:abc"
  }
  expect_failures = [var.image]
}

# ---------------------------------------------------------------- ports, service and replicas

run "container_port_zero" {
  command = plan
  variables {
    container_port = 0
  }
  expect_failures = [var.container_port]
}

run "container_port_too_high" {
  command = plan
  variables {
    container_port = 65536
  }
  expect_failures = [var.container_port]
}

run "service_port_zero" {
  command = plan
  variables {
    service_port = 0
  }
  expect_failures = [var.service_port]
}

run "service_port_too_high" {
  command = plan
  variables {
    service_port = 70000
  }
  expect_failures = [var.service_port]
}

run "service_type_wrong_case" {
  command = plan
  variables {
    service_type = "Loadbalancer"
  }
  expect_failures = [var.service_type]
}

run "service_type_unknown" {
  command = plan
  variables {
    service_type = "ExternalName"
  }
  expect_failures = [var.service_type]
}

run "replicas_zero" {
  command = plan
  variables {
    replicas = 0
  }
  expect_failures = [var.replicas]
}

run "replicas_above_ten" {
  command = plan
  variables {
    replicas = 11
  }
  expect_failures = [var.replicas]
}

# ---------------------------------------------------------------- CPU and memory quantities

run "cpu_request_not_a_number" {
  command = plan
  variables {
    cpu_request = "abc"
  }
  expect_failures = [var.cpu_request]
}

run "cpu_request_decimal_millicores" {
  command = plan
  variables {
    cpu_request = "1.5m"
  }
  expect_failures = [var.cpu_request]
}

run "cpu_request_empty" {
  command = plan
  variables {
    cpu_request = ""
  }
  expect_failures = [var.cpu_request]
}

run "cpu_limit_wrong_unit" {
  command = plan
  variables {
    cpu_limit = "100M"
  }
  expect_failures = [var.cpu_limit]
}

run "memory_request_lower_case_unit" {
  command = plan
  variables {
    memory_request = "128mi"
  }
  expect_failures = [var.memory_request]
}

run "memory_request_decimal" {
  command = plan
  variables {
    memory_request = "1.5Gi"
  }
  expect_failures = [var.memory_request]
}

run "memory_limit_not_a_number" {
  command = plan
  variables {
    memory_limit = "abc"
  }
  expect_failures = [var.memory_limit]
}

# ---------------------------------------------------------------- env

run "env_key_starts_with_digit" {
  command = plan
  variables {
    env = { "1BAD" = "x" }
  }
  expect_failures = [var.env]
}

run "env_key_with_dash" {
  command = plan
  variables {
    env = { "has-dash" = "x" }
  }
  expect_failures = [var.env]
}

run "env_key_with_space" {
  command = plan
  variables {
    env = { "has space" = "x" }
  }
  expect_failures = [var.env]
}

run "env_one_bad_key_among_good_ones" {
  command = plan
  variables {
    env = { GOOD = "x", "bad-key" = "y" }
  }
  expect_failures = [var.env]
}

# ---------------------------------------------------------------- secret

run "secret_value_empty" {
  command = plan
  variables {
    secret_value = ""
  }
  expect_failures = [var.secret_value]
}

run "secret_revision_zero" {
  command = plan
  variables {
    secret_revision = 0
  }
  expect_failures = [var.secret_revision]
}

# ---------------------------------------------------------------- autoscaler

run "hpa_min_zero" {
  command = plan
  variables {
    hpa_min_replicas = 0
  }
  expect_failures = [var.hpa_min_replicas]
}

run "hpa_max_below_min" {
  command = plan
  variables {
    hpa_min_replicas = 3
    hpa_max_replicas = 2
  }
  expect_failures = [var.hpa_max_replicas]
}

run "hpa_cpu_target_zero" {
  command = plan
  variables {
    hpa_cpu_target_percent = 0
  }
  expect_failures = [var.hpa_cpu_target_percent]
}

run "hpa_cpu_target_above_100" {
  command = plan
  variables {
    hpa_cpu_target_percent = 101
  }
  expect_failures = [var.hpa_cpu_target_percent]
}
