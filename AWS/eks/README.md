# Amazon EKS cluster with managed nodes

A minimal Amazon EKS cluster built from plain Terraform resources. It creates a VPC with the [`vpc`](../modules/vpc/) module, an EKS control plane, and a managed node group in the private subnets.

The point of this example is to show **what EKS needs**, one resource at a time. Most teams use the community module `terraform-aws-modules/eks/aws` in production (see [In production](#in-production)), and it is much easier to understand once you have seen what it builds.

```text
 you / kubectl ──► EKS control plane (run by AWS)
                        │  uses the cluster IAM role
                        ▼
              managed node group (EC2, private subnets)
                        │  uses the node IAM role
                        ▼
   VPC: public subnets (load balancers) + private subnets (nodes) + NAT Gateway
```

## What it creates

| Resource | Notes |
| --- | --- |
| `module.vpc` | Two public and two private subnets, an Internet Gateway, **one** NAT Gateway, and free S3 and DynamoDB endpoints. Subnets carry the `kubernetes.io/role/elb` and `internal-elb` tags |
| `aws_iam_role.cluster` | Trusted by `eks.amazonaws.com`, with `AmazonEKSClusterPolicy` |
| `aws_iam_role.node` | Trusted by `ec2.amazonaws.com`, with the worker node, CNI and ECR read-only policies (attached with `for_each`) |
| `aws_eks_cluster.this` | The control plane. Public endpoint limited to your IP, private endpoint on, access entries, `STANDARD` upgrade policy |
| `aws_eks_node_group.this` | Managed nodes on Amazon Linux 2023 (`t3.medium`, 2 by default) in the private subnets |

The default add-ons (VPC CNI, kube-proxy and CoreDNS) are installed by EKS itself.

## What it demonstrates

- Building on a local module (`../modules/vpc`) and using its outputs
- IAM trust policies with `aws_iam_policy_document`, and attaching AWS-managed policies with `for_each`
- Explicit `depends_on` where Terraform cannot see a dependency (the IAM policy attachments)
- Cross-variable validation, such as `min <= desired <= max`
- Testing with a mocked provider, including `expect_failures` on every input rule

## Prerequisites

- Terraform `>= 1.15`
- AWS credentials with permission to create VPC, IAM and EKS resources
- [`kubectl`](https://kubernetes.io/docs/tasks/tools/) and the [AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html), to use the cluster

## Variables

Copy [`terraform.tfvars.example`](terraform.tfvars.example) to `terraform.tfvars` and edit it. The first four are required.

| Name | Default | Description |
| --- | --- | --- |
| `region` | required | AWS region, for example `us-east-1` |
| `name` | required | Name of the cluster. Also prefixes the VPC, the IAM roles and the node group (2-32 characters) |
| `kubernetes_version` | required | Kubernetes version as `1.NN`. No default on purpose, because any default goes stale. See [Kubernetes version](#kubernetes-version) |
| `public_access_cidrs` | required | CIDRs allowed to reach the Kubernetes API from the internet, normally your own IP with `/32`. `0.0.0.0/0` is rejected |
| `vpc_cidr` | `10.0.0.0/16` | IPv4 CIDR of the VPC |
| `public_subnet_cidrs` | two `/24`s | At least 2, each a `/24` inside `vpc_cidr`, in different AZs |
| `private_subnet_cidrs` | two `/24`s | At least 2, each a `/24` inside `vpc_cidr`, in different AZs |
| `node_instance_types` | `["t3.medium"]` | Instance types of the nodes. The image is x86, so use x86 types |
| `node_min_size`, `node_desired_size`, `node_max_size` | 1, 2, 3 | Node group scaling. Must satisfy `min <= desired <= max` |
| `enabled_cluster_log_types` | `[]` | Control plane logs to send to CloudWatch. Off by default because logs cost money |
| `tags` | `{}` | Tags added to every taggable resource |

### Kubernetes version

Pick a version that is in **standard support** on the [EKS version calendar](https://docs.aws.amazon.com/eks/latest/userguide/kubernetes-versions.html). A version that has left standard support costs six times as much per hour (extended support, $0.60 instead of $0.10), and EKS only offers versions it has released, so a version that is too new is rejected. The cluster's `upgrade_policy` is set to `STANDARD`, so it upgrades itself at the end of standard support instead of entering paid extended support.

## Usage

```bash
cp terraform.tfvars.example terraform.tfvars   # then edit it
terraform init
terraform plan
terraform apply
```

Creating the cluster takes about 10 minutes, and the node group a few more.

Then connect `kubectl`:

```bash
$(terraform output -raw update_kubeconfig_command)
kubectl get nodes
```

You can run `kubectl` because the cluster creator is made cluster admin (`bootstrap_cluster_creator_admin_permissions`), and the public endpoint is open to `public_access_cidrs`. If your IP changes, update the variable and apply again. To give other people access, create EKS access entries for them (not included here).

## Cost

> **This example costs money while it runs, roughly $0.25 per hour (about $170 a month) in `us-east-1`.** Check current pricing, and run `terraform destroy` as soon as you are done.

| Part | Roughly |
| --- | --- |
| EKS control plane (standard support) | $0.10 per hour |
| Two `t3.medium` nodes | $0.08 per hour |
| One NAT Gateway and its Elastic IP | $0.05 per hour, plus data processing |

## Clean up

```bash
terraform destroy
```

If you created Kubernetes `Service`s of type `LoadBalancer` or volumes inside the cluster, **delete them first** (`kubectl delete svc ...`). Their AWS load balancers and network interfaces are not managed by Terraform, and they block the VPC from being deleted.

If you turned on cluster logging, EKS creates a CloudWatch log group (`/aws/eks/<name>/cluster`) that Terraform does not manage. Delete it by hand after destroying.

## Outputs

| Name | Description |
| --- | --- |
| `cluster_name` | Name of the cluster |
| `cluster_endpoint` | URL of the Kubernetes API |
| `cluster_certificate_authority_data` | Base64 CA certificate. With the endpoint and name, this is what a Kubernetes or Helm provider needs |
| `update_kubeconfig_command` | The `aws eks update-kubeconfig` command for this cluster |
| `vpc_id` | ID of the VPC |
| `private_subnet_ids` | IDs of the private subnets where the nodes run |

## Design notes

- **One NAT Gateway, fixed.** Nodes sit in private subnets and need a way out to register with the control plane and pull images. Without a NAT they never join, and the node group fails after a long wait. `single` is the cheapest option that works.
- **Private endpoint access is on.** The nodes reach the API from inside the VPC. If it were off, their traffic would leave through the NAT and be blocked by `public_access_cidrs`, which only lists your IP.
- **Dependencies you cannot see.** Terraform does not know the cluster needs its IAM policies attached first, because it only uses the role's ARN. The `depends_on` arguments on the cluster and node group make sure the policies exist before they are used and are removed after.
- **Subnets are `/24`.** With the VPC CNI, every pod gets its own VPC IP address, so very small subnets run out quickly.

## Tests

```bash
terraform init -backend=false
terraform test
```

The tests in [`tests/validation.tftest.hcl`](tests/validation.tftest.hcl) check that every input rule accepts good values and rejects bad ones. The tests in [`tests/resources.tftest.hcl`](tests/resources.tftest.hcl) check the VPC wiring, both IAM roles, the cluster, the node group and the outputs. They use a mocked AWS provider, so no credentials are needed and nothing is created.

Tests cannot check that one resource waits for another. That is the reason `terraform graph` is worth a look when you change a dependency.

## In production

Most teams use the community module [`terraform-aws-modules/eks/aws`](https://registry.terraform.io/modules/terraform-aws-modules/eks/aws/latest). It covers what this example leaves out and is maintained by many contributors. This example is for understanding the pieces; use the module when you need a cluster you will run for a long time. [`AWS/eks-community-modules`](../eks-community-modules/) builds the same cluster with the community VPC and EKS modules, including the defaults you have to override.

## Not included (yet)

OIDC provider and IAM roles for service accounts (or EKS Pod Identity), managed add-ons such as the EBS CSI driver, the AWS Load Balancer Controller, Karpenter, secrets encryption with KMS, a private-only API endpoint, Fargate, multiple node groups and access entries for other users.
