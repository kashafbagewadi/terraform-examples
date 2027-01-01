# Terraform Examples

[![Terraform](https://github.com/kashafbagewadi/terraform-examples/actions/workflows/terraform.yml/badge.svg)](https://github.com/kashafbagewadi/terraform-examples/actions/workflows/terraform.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

Hands-on, reusable Terraform examples for **AWS** and **Kubernetes**. Each example is self-contained, so you can read it, run it and adapt it to your own infrastructure. The repository is aimed at beginners learning Terraform, and at practitioners who want a quick reference for common patterns.

## What you will find here

| Example | Concepts covered | Location |
| --- | --- | --- |
| **Reusable EC2 module** | Modules, input variables, outputs, tagging | [`AWS/modules/ec2-instance`](AWS/modules/ec2-instance/) |
| **VPC module** | Public and private subnets across AZs, IGW, NAT modes, `for_each` over AZs, `precondition` checks, `terraform test` | [`AWS/modules/vpc`](AWS/modules/vpc/) |
| **VPC example** | Calling a module from a root config, re-exporting outputs, per-tier subnet tags (EKS-ready), NAT cost modes, testing module wiring | [`AWS/vpc`](AWS/vpc/) |
| **EKS cluster** | A Kubernetes cluster from plain resources: IAM roles and trust policies, control plane, managed node group, `depends_on`, cross-variable validation | [`AWS/eks`](AWS/eks/) |
| **EKS with community modules** | The same cluster using `terraform-aws-modules/vpc` and `terraform-aws-modules/eks`: module defaults to override, pinned module versions, what tests can and cannot see | [`AWS/eks-community-modules`](AWS/eks-community-modules/) |
| **Multiple instances with `for_each`** | Calling a module, `for_each`, `each.key`, S3 backend | [`AWS/ec2-instances`](AWS/ec2-instances/) |
| **Remote state backend** | S3 bucket, DynamoDB state locking, bootstrap pattern | [`AWS/remote-backend`](AWS/remote-backend/) |
| **Web app module (Kubernetes)** | Namespace, ConfigMap, write-only Secret, Deployment, Service and autoscaler on any cluster, selector labels, probes, resource limits, ephemeral inputs, `terraform test` for every resource | [`kubernetes/modules/web-app`](kubernetes/modules/web-app/) |
| **Web app on minikube** | The module on a local cluster, a pinned kubeconfig context, an ephemeral secret, no cloud cost | [`kubernetes/local`](kubernetes/local/) |
| **FastAPI app on EC2** | VPC networking, security groups, key pairs, SSM AMI lookup, `file` and `remote-exec` provisioners, systemd | [`apps/python-fastapi-on-ec2`](apps/python-fastapi-on-ec2/) |
| **Node.js app on Elastic Beanstalk with CodePipeline** | CI/CD from GitHub to Beanstalk, a GitHub App connection (no token), a scoped pipeline role, `check` blocks, a private artifact bucket, tests of a computed-value check | [`apps/nodejs-beanstalk-codepipeline`](apps/nodejs-beanstalk-codepipeline/) |

## Repository structure

The layout follows one rule: **`AWS/` holds individual building blocks** (modules, resources, backend setup), **`kubernetes/` holds objects that run on a cluster**, and **`apps/` holds complete applications** that wire many resources together. Every example has its own README and, where it takes inputs, a `terraform.tfvars.example` file.

```text
.
├── AWS/
│   ├── modules/
│   │   ├── ec2-instance/        # Reusable EC2 module
│   │   └── vpc/                 # Reusable VPC module (subnets, IGW, NAT, routes)
│   ├── vpc/                     # Runnable example that calls the VPC module
│   ├── eks/                     # EKS cluster + managed nodes on top of the VPC module
│   ├── eks-community-modules/   # The same cluster using the community VPC and EKS modules
│   ├── ec2-instances/           # Uses the module with for_each; S3 backend config
│   └── remote-backend/          # One-time bootstrap: state bucket + lock table
├── kubernetes/
│   ├── modules/
│   │   └── web-app/             # Reusable module: namespace, config, secret, deployment, service, autoscaler
│   └── local/                   # Runnable example of the module on minikube
├── apps/
│   ├── python-fastapi-on-ec2/   # Complete app: VPC + EC2 + provisioners + FastAPI
│   └── nodejs-beanstalk-codepipeline/  # Complete CI/CD: GitHub -> CodePipeline -> Elastic Beanstalk
├── .github/workflows/           # CI: terraform fmt + validate for every example
└── LICENSE
```

## Examples

### Reusable Amazon EC2 module ([`AWS/modules/ec2-instance`](AWS/modules/ec2-instance/))

- Launches an EC2 instance with a **public IP address**.
- Applies consistent **`Name` and `Environment` tags** from input variables.
- Exposes the instance's **public IP address** as an output.

### VPC module ([`AWS/modules/vpc`](AWS/modules/vpc/))

- Builds a **VPC with public and private subnets** across Availability Zones, using `for_each` keyed by AZ name so subnets keep stable addresses.
- Adds an **Internet Gateway**, public and per-AZ private **route tables**, and **NAT Gateways** in `none`, `single` or `per_az` mode.
- Adds free **S3 and DynamoDB gateway endpoints** for the private subnets, which cut NAT data charges and keep those services reachable even without a NAT.
- Locks down the **default security group** and tags every resource, with extra **per-tier subnet tags** (for example the `kubernetes.io/role/elb` tags that EKS needs).
- Checks inputs with **variable validation** and cross-input **preconditions** (CIDR overlap, NAT needs a public subnet, AZ count), all covered by `terraform test`.

### VPC example ([`AWS/vpc`](AWS/vpc/))

A runnable root configuration that calls the VPC module, so you can build the whole network with your own CIDRs.

- Passes every module input through from root **variables**, and re-exports the outputs other configurations need (`vpc_id`, `public_subnet_ids`, `private_subnet_ids`, `azs`).
- Shows the **cost trade-off of NAT modes** (`none`, `single`, `per_az`) so you can pick the cheapest option that fits.
- Tests the wiring with a mocked provider, so a variable that is declared but never passed to the module fails in CI.

### EKS cluster ([`AWS/eks`](AWS/eks/))

A minimal Amazon EKS cluster built from plain resources, so you can see what EKS actually needs.

- Builds the network with the **VPC module**, including the subnet tags Kubernetes uses to find subnets for load balancers.
- Creates the **cluster and node IAM roles** with `aws_iam_policy_document` trust policies and AWS-managed policies attached with `for_each`.
- Creates the **EKS control plane** (public endpoint limited to your IP, access entries, no accidental paid extended support) and a **managed node group** in the private subnets.
- Uses explicit **`depends_on`** where Terraform cannot see a dependency, and **cross-variable validation** (`min <= desired <= max`).
- Has a prominent **cost warning**: the control plane, nodes and NAT Gateway cost roughly $0.25 per hour while it runs.
- Points to the community module `terraform-aws-modules/eks/aws` for production use.

### EKS with community modules ([`AWS/eks-community-modules`](AWS/eks-community-modules/))

The same cluster as above, built the way most teams do it: with the community `vpc` and `eks` modules from the Terraform Registry and none of this repository's own modules.

- Shows the **module defaults you must override** so the cluster is usable and not open to the internet (public API CIDRs, cluster admin access, core add-ons, NAT, AZs).
- Pins both modules to **exact versions** and explains how to upgrade them on purpose.
- Keeps the same inputs, validation and outputs as `AWS/eks`, so the two examples can be compared line by line.
- Tests what a root test can see (module outputs), and says clearly what it cannot.

### Web app module for Kubernetes ([`kubernetes/modules/web-app`](kubernetes/modules/web-app/))

A reusable module that runs one containerized web app on any cluster, using only the `hashicorp/kubernetes` provider.

- Creates a **Namespace, ConfigMap, Secret, Deployment, Service** and an optional **Horizontal Pod Autoscaler**.
- Stores the secret with a **write-only attribute** fed from an **ephemeral** variable, so the value never reaches the plan or the state.
- Keeps a **stable selector label** apart from the caller's labels, so extra labels cannot break the Deployment.
- Sets **probes, requests and limits** and a hardened security context (non-root, no privilege escalation, all capabilities dropped).
- Lets the autoscaler own the replica count without Terraform resetting it.
- Checks inputs with **variable validation** and covers every resource with `terraform test` against a mocked provider, so no cluster is needed.

### Web app on minikube ([`kubernetes/local`](kubernetes/local/))

A runnable root configuration that calls the module on a local cluster, with no cloud account and no cost.

- **Pins the kubeconfig context**, so it can never change a cluster you did not name.
- Takes the secret from an environment variable and never from a file.
- Outputs a ready-to-run `kubectl port-forward` command.

### Multiple instances with `for_each` ([`AWS/ec2-instances`](AWS/ec2-instances/))

- Creates **three instances** (`webserver-one`, `webserver-two`, `webserver-three`) from one module definition using a **`for_each` loop**.
- Stores state remotely in **S3 with DynamoDB locking**.

### Remote state backend ([`AWS/remote-backend`](AWS/remote-backend/))

Terraform needs its backend to exist *before* it can use it, so the backend resources live in a separate bootstrap configuration with local state:

- An **S3 bucket** with versioning, server-side encryption, public access blocked and `prevent_destroy`. The name includes your AWS account ID, so it is globally unique.
- A **DynamoDB lock table** (`PAY_PER_REQUEST`) to prevent concurrent state changes.

Apply it once, then put the bucket name in [`AWS/ec2-instances/backend.tf`](AWS/ec2-instances/backend.tf). Backend blocks cannot use variables, so the values are hardcoded.

### Deploy a Python FastAPI app on EC2 ([`apps/python-fastapi-on-ec2`](apps/python-fastapi-on-ec2/))

An end-to-end example that builds the network, launches a server and deploys an application, all from Terraform.

- **Networking:** VPC, public subnet, Internet Gateway, route table and association.
- **Security:** a security group that allows HTTP (80) from anywhere and SSH (22) only from your IP.
- **Compute:** an Ubuntu 24.04 EC2 instance. The AMI ID is resolved at plan time from the official **Canonical SSM parameter**, so it never goes stale.
- **Provisioning:** Terraform **provisioners** copy the app to the instance, install Python and a virtual environment, and register the app as a **systemd service** that starts on boot and restarts on failure.
- **Application:** a minimal FastAPI app with a `GET /` endpoint, served by Uvicorn on port 80.
- **Output:** the `api-endpoint` URL of the running API.

### Deploy a Node.js app with Elastic Beanstalk and CodePipeline ([`apps/nodejs-beanstalk-codepipeline`](apps/nodejs-beanstalk-codepipeline/))

A complete CI/CD setup: push to a GitHub branch and the new code is deployed to Elastic Beanstalk, with every piece created by Terraform.

- **Source:** a CodeConnections connection to your existing GitHub repository, so no token is stored anywhere. Authorizing it is one manual console step, which the README walks through.
- **Pipeline:** `Source` and `Deploy` stages, with the repository, branch and environment passed in as variables rather than hardcoded.
- **Runtime:** a single-instance Beanstalk environment on the newest Amazon Linux 2023 Node.js platform, with least-privilege instance and service roles.
- **Storage:** a private, versioned, encrypted artifact bucket whose old objects expire.
- **Safety:** a `check` block warns while the connection is still `PENDING`, and a scoped pipeline role with one documented wildcard statement.
- **Cost warning:** a running instance and one V1 pipeline are billable, so the README says so and explains how to destroy it.

## Quality checks

Inputs are checked with Terraform [`validation`](https://developer.hashicorp.com/terraform/language/expressions/custom-conditions#input-variable-validation) blocks, so mistakes such as an invalid CIDR, a malformed AMI ID or SSH open to `0.0.0.0/0` fail at plan time with a clear message. Each example has `terraform test` files (`tests/*.tftest.hcl`) that check both accepted and rejected values, or that inputs and outputs are wired correctly, against a mocked provider, so they run without credentials, a cluster or cost.

A [GitHub Actions workflow](.github/workflows/terraform.yml) runs `terraform fmt -check`, `terraform init -backend=false`, `terraform validate` and `terraform test` for every example on each push and pull request, so the examples stay valid. No AWS credentials or Kubernetes cluster are needed.

## Prerequisites

- [Terraform](https://developer.hashicorp.com/terraform/install) **>= 1.15**
- An **AWS account** and credentials configured locally (for example `aws configure` or environment variables)
- For the Kubernetes examples: [`kubectl`](https://kubernetes.io/docs/tasks/tools/) and a cluster, such as [minikube](https://minikube.sigs.k8s.io/docs/start/)
- An RSA SSH key pair at `~/.ssh/id_rsa` and `~/.ssh/id_rsa.pub`, required by the FastAPI example only. The key must have no passphrase. You can change the paths in its `main.tf`.

## Quick start

Each example has its own README with full steps. In short, from the example's directory:

```bash
terraform init
terraform validate
terraform plan
terraform apply
terraform destroy   # when you are done
```

For example, to deploy the FastAPI app (replace the IP with your own):

```bash
cd apps/python-fastapi-on-ec2
terraform init
terraform apply -var 'myIP=203.0.113.5/32'
curl "$(terraform output -raw api-endpoint)"
# {"message":"Hello from  FastAPI!!!"}
```

The `AWS/ec2-instances` example needs the remote backend first. See [`AWS/remote-backend`](AWS/remote-backend/).

To try the Kubernetes module on a local cluster:

```bash
minikube start && minikube addons enable metrics-server
cd kubernetes/local
export TF_VAR_secret_value="choose-something"
terraform init && terraform apply
```

> **Cost warning:** these examples create real AWS resources (EC2, VPC components, S3, DynamoDB, EKS, Elastic Beanstalk and CodePipeline) that can incur charges. Always review `terraform plan` before applying, and run `terraform destroy` when finished.

## Security notes

- Never commit state files or `*.tfvars`. They can contain secrets, and the included [`.gitignore`](.gitignore) excludes them along with `.terraform/` directories.
- Always pass your own `/32` address as `myIP`. The variable rejects `0.0.0.0/0`.
- Copy `terraform.tfvars.example` to `terraform.tfvars` for your own values. The real `terraform.tfvars` is git-ignored, the `.example` file is committed.
- Pass secrets through environment variables (`TF_VAR_...`), not files. The Kubernetes module takes its secret as an ephemeral variable, so the value is not stored in the state.
- The Kubernetes examples pin the kubeconfig context, so they cannot change a cluster you did not name.
- Provider lock files (`.terraform.lock.hcl`) are committed on purpose to pin provider versions.

## Contributing

Suggestions and improvements are welcome. Open an issue or pull request with a clear description of the change. Please run `terraform fmt -recursive` and `terraform test` (in the example you changed) before committing, since CI checks both. If you add or change a validation rule, add a matching test.

## License

Released under the [MIT License](LICENSE).

## Resources

- [Terraform documentation](https://developer.hashicorp.com/terraform/docs)
- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [Terraform Kubernetes Provider](https://registry.terraform.io/providers/hashicorp/kubernetes/latest/docs)
- [FastAPI documentation](https://fastapi.tiangolo.com/)
