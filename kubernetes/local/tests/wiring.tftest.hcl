# Tests that the local example wires its variables into the web-app module.
# Run with: terraform test
# The Kubernetes provider is mocked, so no cluster is needed and nothing is created.

mock_provider "kubernetes" {}

variables {
  secret_value = "s3cret"
}

run "defaults_target_minikube_and_the_hello_web_app" {
  command = plan

  assert {
    condition     = output.namespace == "hello-web" && output.service_name == "hello-web"
    error_message = "The default app should be named hello-web"
  }

  assert {
    condition     = output.port_forward_command == "kubectl --context minikube -n hello-web port-forward svc/hello-web 8080:80"
    error_message = "The port-forward command should pin the minikube context and use the module's service"
  }
}

run "name_and_context_flow_into_the_outputs" {
  command = plan
  variables {
    name         = "demo"
    kube_context = "my-local"
  }

  assert {
    condition     = output.namespace == "demo" && output.service_name == "demo"
    error_message = "name should reach the module"
  }

  assert {
    condition     = output.port_forward_command == "kubectl --context my-local -n demo port-forward svc/demo 8080:80"
    error_message = "The port-forward command should use the chosen context and name"
  }
}

run "empty_kube_context_is_rejected" {
  command = plan
  variables {
    kube_context = ""
  }

  expect_failures = [var.kube_context]
}

run "blank_kube_context_is_rejected" {
  command = plan
  variables {
    kube_context = "   "
  }

  expect_failures = [var.kube_context]
}
