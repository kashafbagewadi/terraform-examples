# EKS cluster with the community modules

The same Amazon EKS cluster as [`AWS/eks`](../eks/), built the way most teams do it in practice: with the community modules [`terraform-aws-modules/vpc/aws`](https://registry.terraform.io/modules/terraform-aws-modules/vpc/aws/latest) and [`terraform-aws-modules/eks/aws`](https://registry.terraform.io/modules/terraform-aws-modules/eks/aws/latest). Nothing from this repository's own modules is used.

Read [`AWS/eks`](../eks/) first if you want to understand what EKS needs. Use this one when you want a short configuration that you can adapt for real use.

```text
 you / kubectl ──► EKS control plane (run by AWS)
                        │
                        ▼
              managed node group (EC2, private subnets)
                        │
                        ▼
   VPC: public subnets (load balancers) + private subnets (nodes) + NAT Gateway
```

## What it creates

You write about 55 lines of Terraform in `main.tf` and `eks.tf`, against about 100 in [`AWS/eks`](../eks/). The modules create the rest.

| You write | The module creates |
| --- | --- |
| `module "vpc"` in [`main.tf`](main.tf) | VPC, public and private subnets, Internet Gateway, one NAT Gateway and its Elastic IP, route tables and associations, a locked-down default security group |
| `module "eks"` in [`eks.tf`](eks.tf) | The cluster and its IAM role, the node IAM role, a managed node group, the `coredns`, `kube-proxy` and `vpc-cni` add-ons, a cluster access entry for you, a CloudWatch log group, a **KMS key** for secrets encryption, an **OIDC provider** (for IAM roles for service accounts), and cluster and node security groups |

The last row is the main difference from `AWS/eks`: the module does more than the minimum by default. That is convenient, but you should know what you are getting.

## Compared with `AWS/eks`

| | [`AWS/eks`](../eks/) | This example |
| --- | --- | --- |
| Approach | Plain resources and our VPC module | Two community modules |
| Files | `main.tf`, `iam.tf`, `eks.tf`, `outputs.tf` | `main.tf`, `eks.tf`, `outputs.tf` (no IAM file: the module creates the roles) |
| Core add-ons | Installed by EKS automatically | **Must be listed in `addons`** |
| Subnet AZs | Picked by our VPC module | You pick them with a data source |
| Secrets encryption (KMS) | Not included | On by default |
| IAM roles for service accounts (OIDC) | Not included | On by default |
| Inputs and outputs | Same | Same |
| Tests | Check resources directly | Check module outputs only |

## Defaults you must override

Copying the modules with their defaults gives a cluster you cannot use, or one that is open to the internet. This example sets each of these on purpose:

| Setting | Module default | This example | Why |
| --- | --- | --- | --- |
| EKS `endpoint_public_access` | `false` | `true` | So `kubectl` works from your machine |
| EKS `endpoint_public_access_cidrs` | `["0.0.0.0/0"]` | `var.public_access_cidrs` | Turning on public access without this opens the Kubernetes API to the whole internet |
| EKS `enable_cluster_creator_admin_permissions` | `false` | `true` | Otherwise nobody, including you, can run `kubectl` |
| EKS `authentication_mode` | `API_AND_CONFIG_MAP` | `API` | Use EKS access entries only |
| EKS `addons` | none | `coredns`, `kube-proxy`, `vpc-cni` | The module creates the cluster without add-ons. Nodes join but never become `Ready` without a network plugin |
| EKS `upgrade_policy` | not set | `STANDARD` | Upgrade at the end of standard support instead of entering paid extended support |
| EKS `enabled_log_types` | `audit`, `api`, `authenticator` | `[]` | CloudWatch logs cost money |
| VPC `enable_nat_gateway`, `single_nat_gateway` | both `false` | both `true` | Nodes in private subnets need a way out to join the cluster |
| VPC `azs` | `[]` | first N AZs of the region | The module does not choose AZs for you |

## Prerequisites

- Terraform `>= 1.15`
- AWS credentials with permission to create VPC, IAM, KMS and EKS resources
- [`kubectl`](https://kubernetes.io/docs/tasks/tools/) and the [AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html), to use the cluster

## Variables

The inputs are the same as in [`AWS/eks`](../eks/README.md#variables). Copy [`terraform.tfvars.example`](terraform.tfvars.example) to `terraform.tfvars` and edit it. The first four are required.

| Name | Default | Description |
| --- | --- | --- |
| `region` | required | AWS region, for example `us-east-1` |
| `name` | required | Name of the cluster. Also names the VPC (2-32 characters) |
| `kubernetes_version` | required | Kubernetes version as `1.NN`. Pick one in standard support on the [EKS version calendar](https://docs.aws.amazon.com/eks/latest/userguide/kubernetes-versions.html) |
| `public_access_cidrs` | required | CIDRs allowed to reach the Kubernetes API, normally your own IP with `/32`. `0.0.0.0/0` is rejected |
| `vpc_cidr` | `10.0.0.0/16` | IPv4 CIDR of the VPC |
| `public_subnet_cidrs` | two `/24`s | At least 2, one per AZ, in AZ order |
| `private_subnet_cidrs` | two `/24`s | At least 2, one per AZ, in AZ order |
| `node_instance_types` | `["t3.medium"]` | Instance types of the nodes (x86) |
| `node_min_size`, `node_desired_size`, `node_max_size` | 1, 2, 3 | Must satisfy `min <= desired <= max` |
| `enabled_cluster_log_types` | `[]` | Control plane logs to send to CloudWatch |
| `tags` | `{}` | Tags added to every taggable resource |

The community VPC module does not validate CIDRs and does not reject an open API endpoint, so the validation in [`variables.tf`](variables.tf) is what protects you here.

## Usage

```bash
cp terraform.tfvars.example terraform.tfvars   # then edit it
terraform init
terraform plan
terraform apply
```

Creating the cluster takes about 10 minutes, and the node group a few more. Then connect `kubectl`:

```bash
$(terraform output -raw update_kubeconfig_command)
kubectl get nodes
```

## Cost

> **This example costs money while it runs, roughly $0.25 per hour (about $170 a month) in `us-east-1`.** Check current pricing, and run `terraform destroy` as soon as you are done.

It costs the same as [`AWS/eks`](../eks/README.md#cost), plus a **KMS key** (about $1 a month while it exists). The key is not removed straight away on destroy. AWS schedules it for deletion after a waiting period, 30 days by default.

## Clean up

```bash
terraform destroy
```

Delete any Kubernetes `Service`s of type `LoadBalancer` and any volumes you created in the cluster **first**. Their AWS load balancers and network interfaces are not managed by Terraform and stop the VPC from being deleted. The CloudWatch log group is managed by the module, so it is removed with everything else.

## Outputs

Same names as [`AWS/eks`](../eks/README.md#outputs): `cluster_name`, `cluster_endpoint`, `cluster_certificate_authority_data`, `update_kubeconfig_command`, `vpc_id` and `private_subnet_ids`. Anything that consumes one example can use the other.

## Pinned versions

Both modules are pinned to an **exact version** (`6.9.0` for the VPC module and `21.31.0` for the EKS module). They release every few weeks, and a range such as `~> 21.0` could change your plan without any change from you. Upgrade on purpose: change the version, run `terraform init -upgrade` and `terraform plan`, and read the module's release notes first, because major versions rename inputs.

The EKS module also uses the `tls`, `time`, `cloudinit` and `null` providers. [`.terraform.lock.hcl`](.terraform.lock.hcl) pins them along with AWS provider 6.75. Provider lock files do not cover modules, which is why the module versions are exact.

## Tests

```bash
terraform init -backend=false
terraform test
```

The tests in [`tests/validation.tftest.hcl`](tests/validation.tftest.hcl) check that every input rule accepts good values and rejects bad ones. The tests in [`tests/resources.tftest.hcl`](tests/resources.tftest.hcl) check the VPC layout, the AZ check, the cluster name and version, the add-ons, the node group and the outputs. They use a mocked AWS provider, so no credentials are needed and nothing is created.

A root test can only read a module's **outputs**, not the resources inside it. That means some settings cannot be tested, such as the public endpoint CIDRs, which no output exposes. Review `eks.tf` when you change them.

## Not included (yet)

Pod Identity, extra add-ons such as the EBS CSI driver, the AWS Load Balancer Controller, Karpenter, a private-only API endpoint, Fargate, multiple node groups, and access entries for other users. The S3 and DynamoDB gateway endpoints that our own VPC module creates live in a separate submodule (`vpc-endpoints`) of the community VPC module and are left out.
