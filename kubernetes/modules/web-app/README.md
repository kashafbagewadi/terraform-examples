# Web app module for Kubernetes

A reusable module that runs one containerized web app on any Kubernetes cluster: a Namespace, a ConfigMap, a Secret, a Deployment, a Service and an optional Horizontal Pod Autoscaler. It uses only the `hashicorp/kubernetes` provider, so it works the same on minikube, EKS or any other cluster.

## What it creates

| Resource | Purpose |
| --- | --- |
| `kubernetes_namespace_v1` | A namespace named after the app, so everything is isolated and easy to delete |
| `kubernetes_config_map_v1` | Plain settings from `env`, loaded into the container as environment variables |
| `kubernetes_secret_v1` | One secret value, stored with a **write-only** attribute so it never reaches the plan or the state |
| `kubernetes_deployment_v1` | The pods: probes, resource requests and limits, a hardened security context |
| `kubernetes_service_v1` | A stable address for the pods (`ClusterIP`, `NodePort` or `LoadBalancer`) |
| `kubernetes_horizontal_pod_autoscaler_v2` | Scales the pods on CPU. Created only when `hpa_enabled` is `true` |

## What it demonstrates

- Labels: a small **selector label** that never changes, and a fuller label set for everything else, so a caller's labels cannot break the Deployment's selector
- **Write-only secrets** (`data_wo` with `data_wo_revision`) fed from an **ephemeral** input variable
- Resource requests and limits, named ports and probes, and a non-root pod that drops all Linux capabilities
- Letting an autoscaler own the replica count without Terraform fighting it
- Input validation, including a cross-check between two variables
- Testing every resource with `terraform test` and a mocked provider, so no cluster is needed

## Prerequisites

- Terraform `>= 1.15`
- A Kubernetes cluster, and a configured `kubernetes` provider in the calling configuration. The module does not configure the provider itself.
- For the autoscaler: a metrics server in the cluster (`metrics-server`). Without it the autoscaler cannot read CPU and never scales.

## Usage

```hcl
provider "kubernetes" {
  config_path    = "~/.kube/config"
  config_context = "minikube"   # always name the cluster you mean
}

module "web_app" {
  source = "../modules/web-app"

  name         = "hello-web"
  secret_value = var.secret_value   # an ephemeral variable in the caller
}
```

[`../../local`](../../local/) is a complete, runnable example.

## Variables

Only `name` and `secret_value` are required. Everything has validation, so a bad value fails at plan time with a clear message.

| Name | Default | Description |
| --- | --- | --- |
| `name` | required | App name. Also the namespace name. A lowercase DNS label, up to 63 characters |
| `secret_value` | required | The secret value. Ephemeral and sensitive, must not be empty |
| `secret_revision` | `1` | Increase it to apply a new `secret_value` (see below) |
| `image` | `nginxinc/nginx-unprivileged:1.30-alpine` | Container image. Must have an explicit tag, and `latest` is rejected |
| `container_port` | `8080` | Port the container listens on (1-65535) |
| `service_port` | `80` | Port the Service exposes (1-65535) |
| `service_type` | `"ClusterIP"` | `ClusterIP`, `NodePort` or `LoadBalancer` |
| `replicas` | `2` | Pod count when the autoscaler is off (1-10) |
| `cpu_request` / `cpu_limit` | `100m` / `250m` | CPU quantities, such as `250m` or `0.5` |
| `memory_request` / `memory_limit` | `64Mi` / `128Mi` | Memory quantities, such as `128Mi` or `1Gi` |
| `env` | `{}` | Environment variables for the container. Keys must be valid variable names |
| `hpa_enabled` | `true` | Create the autoscaler |
| `hpa_min_replicas` | `2` | Autoscaler minimum |
| `hpa_max_replicas` | `5` | Autoscaler maximum. Must be at least the minimum |
| `hpa_cpu_target_percent` | `70` | Average CPU, as a percentage of the CPU **request**, that the autoscaler aims for (1-100) |
| `labels` | `{}` | Extra labels for every object |

## Outputs

| Name | Description |
| --- | --- |
| `namespace` | The namespace the app runs in |
| `deployment_name` | Name of the Deployment |
| `service_name` | Name of the Service |
| `service_port` | Port the Service exposes |
| `service_type` | Type of the Service |
| `hpa_name` | Name of the autoscaler, or `null` when it is disabled |

## How it works

### Labels

Every object gets the caller's `labels`, then `app.kubernetes.io/name` and `app.kubernetes.io/managed-by`. The module's own labels win, so a caller cannot override them.

The Deployment and the Service select pods using **only** `app.kubernetes.io/name`. A selector cannot be changed after the Deployment exists, so it must not depend on labels the caller may change.

### The secret

`secret_value` is an **ephemeral** variable and the Secret uses the write-only attribute `data_wo`. Terraform sends the value to the cluster but never writes it to the plan or the state file. The Deployment reads it as the environment variable `APP_SECRET`.

Because Terraform never stores the value, it cannot tell when the value changes. To rotate it, pass the new `secret_value` **and** increase `secret_revision`. Environment variables are read when a pod starts, so then restart the pods:

```bash
kubectl -n <name> rollout restart deployment/<name>
```

The module ignores the `kubectl.kubernetes.io/restartedAt` annotation that `rollout restart` adds, so a restart done this way does not show up as a change in the next plan.

### Replicas and the autoscaler

With `hpa_enabled = true` the Deployment leaves `replicas` unset, so the autoscaler decides the count and Terraform does not reset it on the next apply. With `hpa_enabled = false`, `replicas` sets it.

The autoscaler measures CPU against the CPU **request**. A very low request makes the app scale up too eagerly, so size it from real usage.

Right after `apply` the autoscaler shows `cpu: <unknown>` for a minute or two, until the metrics server has its first reading. That is normal. If it never goes away, the metrics server is missing or unhealthy.

### Security defaults

The pod runs as non-root with the `RuntimeDefault` seccomp profile, and the container repeats `runAsNonRoot` because a container setting overrides the pod's. The container cannot gain privileges and drops every Linux capability. The default image, `nginx-unprivileged`, is built to run this way on port 8080.

The root file system is **not** read-only, because nginx needs writable temporary directories. Adding a read-only file system means mounting `emptyDir` volumes for those paths.

### Waiting for the rollout

`wait_for_rollout` is on and create and update time out after five minutes. A bad image tag or a pod that never becomes ready makes `apply` fail, instead of reporting success on a broken app.

## Validation

| Input | Rejected when |
| --- | --- |
| `name` | Not a lowercase DNS label, or longer than 63 characters |
| `image` | It has no tag, or the tag is `latest` |
| `container_port`, `service_port` | Outside 1-65535 |
| `service_type` | Not `ClusterIP`, `NodePort` or `LoadBalancer` |
| `replicas` | Outside 1-10 |
| CPU and memory values | Not a valid Kubernetes quantity |
| `env` | A key is not a valid environment variable name |
| `secret_value` | Empty |
| `secret_revision`, `hpa_min_replicas` | Below 1 |
| `hpa_max_replicas` | Below `hpa_min_replicas` |
| `hpa_cpu_target_percent` | Outside 1-100 |

## Tests

```bash
terraform init -backend=false
terraform test
```

The tests mock the `kubernetes` provider, so they need no cluster and create nothing. [`tests/validation.tftest.hcl`](tests/validation.tftest.hcl) covers accepted and rejected inputs. [`tests/resources.tftest.hcl`](tests/resources.tftest.hcl) checks the objects the module builds: labels and selectors, ports and probes, requests and limits, the security context, the secret reference, the Service, the autoscaler and the outputs.

Two things a plan cannot show: the secret's value (write-only values never appear) and the replica count while the autoscaler is on (the cluster decides it). The tests check the surrounding settings instead.

## Not included

To keep the module small it has no Ingress, volumes or persistent storage, network policies, quotas or pod disruption budgets. Each is a natural next step.
