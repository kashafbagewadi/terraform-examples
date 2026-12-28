# Web app on a local Kubernetes cluster

A runnable root configuration that calls the [`web-app`](../modules/web-app/) module on **minikube**. It is the quickest way to see the module work: no cloud account, and nothing to pay for.

## What it demonstrates

- Configuring the `kubernetes` provider from a kubeconfig, and **pinning the context** so it can only ever touch the cluster you name
- Passing a secret through an **ephemeral** variable that is never written to a file, the plan or the state
- Re-exporting module outputs, plus a ready-to-run `kubectl port-forward` command
- Testing the wiring with `terraform test` and a mocked provider

## Prerequisites

- Terraform `>= 1.15`
- [`kubectl`](https://kubernetes.io/docs/tasks/tools/) and [minikube](https://minikube.sigs.k8s.io/docs/start/), or another local cluster. If you use another one, set `kube_context` to its context name.

Start the cluster and enable the metrics server, which the autoscaler needs to read CPU:

```bash
minikube start
minikube addons enable metrics-server
```

## Variables

All are optional except the secret. Copy [`terraform.tfvars.example`](terraform.tfvars.example) to `terraform.tfvars` only if you want to change a default.

| Name | Default | Description |
| --- | --- | --- |
| `secret_value` | required | The secret handed to the app as `APP_SECRET`. Ephemeral and sensitive |
| `kubeconfig_path` | `"~/.kube/config"` | Path to your kubeconfig |
| `kube_context` | `"minikube"` | The kubeconfig context to use. Must not be empty |
| `name` | `"hello-web"` | App name, also the namespace |

Set the secret in your environment, never in a file:

```bash
export TF_VAR_secret_value="choose-something"
```

### Why the context is pinned

If `config_context` is left out, the provider uses whichever context is **current** in your kubeconfig. If that is a real cluster, `apply` changes it. Here the context is always set, and the variable rejects an empty value. Check the name with `kubectl config get-contexts`.

## Usage

```bash
terraform init
terraform plan
terraform apply
```

This changes the cluster in the context you chose, but it costs nothing. Then open the app:

```bash
$(terraform output -raw port_forward_command)   # keeps running, stop it with Ctrl-C
# in another terminal:
curl http://localhost:8080
```

You should get the nginx welcome page. Clean up with:

```bash
terraform destroy
```

## Outputs

| Name | Description |
| --- | --- |
| `namespace` | The namespace the app runs in |
| `service_name` | Name of the Service |
| `port_forward_command` | A `kubectl port-forward` command for the app, on local port 8080 |

## Notes

- The first `apply` downloads the container image, which can take a minute. The module waits up to five minutes for the rollout and then fails with the pod's state.
- The module's defaults run two pods and an autoscaler between two and five. Watch it with `kubectl -n hello-web get pods,hpa`. The autoscaler shows `cpu: <unknown>` for the first minute or two, until the metrics server reports.
- This example does not expose the module's `secret_revision`, so changing `TF_VAR_secret_value` alone will not update a secret that already exists. To practice rotation, add a `secret_revision` variable and pass it to the module. See the [module README](../modules/web-app/README.md#the-secret).
- To use a real cluster, such as the one from [`AWS/eks`](../../AWS/eks/), change `kube_context`. Its cost and access rules apply.

## Tests

```bash
terraform init -backend=false
terraform test
```

[`tests/wiring.tftest.hcl`](tests/wiring.tftest.hcl) mocks the provider and checks that the variables reach the module and that the port-forward command uses the chosen context and name. For the module's own tests, see its [README](../modules/web-app/README.md#tests).
