# VPC with public and private subnets

A root configuration that calls the [`vpc`](../modules/vpc/) module to build a complete network: a VPC with public and private subnets across Availability Zones, an Internet Gateway, a NAT Gateway for the private subnets, and free S3 and DynamoDB gateway endpoints.

Use it to try the module with your own CIDRs, or as a starting point for a real environment.

## What it demonstrates

- Calling a local module and passing every input through from root variables
- Re-exporting module outputs so other configurations can use them (for example an EKS or ALB example that needs `vpc_id` and `private_subnet_ids`)
- Subnet-specific tags, such as the ones EKS and the AWS Load Balancer Controller use to discover subnets
- Testing the wiring with `terraform test` and a mocked provider

## Prerequisites

- Terraform `>= 1.15`
- AWS credentials configured locally

State is kept locally by default, so the example runs without any setup. For shared use, add an S3 backend as in [`../ec2-instances/backend.tf`](../ec2-instances/backend.tf), after creating it with [`../remote-backend`](../remote-backend/).

## Variables

Copy [`terraform.tfvars.example`](terraform.tfvars.example) to `terraform.tfvars` and edit it. The first five are required.

| Name | Default | Description |
| --- | --- | --- |
| `region` | required | AWS region to deploy to, for example `us-east-1` |
| `name` | required | Name prefix for every resource (2-32 characters: letters, digits and hyphens) |
| `vpc_cidr` | required | IPv4 CIDR of the VPC, between /16 and /28 |
| `public_subnet_cidrs` | required | CIDRs of the public subnets, one per AZ, in AZ order |
| `private_subnet_cidrs` | required | CIDRs of the private subnets, one per AZ, in AZ order |
| `azs` | `[]` | AZ names. Empty means the region's available AZs. Must belong to `region` |
| `nat_gateway_mode` | `"single"` | `none`, `single` or `per_az`. See the cost note below |
| `enable_s3_gateway_endpoint` | `true` | Create the S3 gateway endpoint |
| `enable_dynamodb_gateway_endpoint` | `true` | Create the DynamoDB gateway endpoint |
| `tags` | `{}` | Tags added to every taggable resource |
| `public_subnet_tags` | `{}` | Extra tags for the public subnets only |
| `private_subnet_tags` | `{}` | Extra tags for the private subnets only |

`region` is validated here, so a typo or an Availability Zone name such as `us-east-1a` fails before the provider is configured. The other variables are validated by the module, so a bad CIDR, an overlap between subnets or a NAT mode that has no public subnet to live in fails at plan time with a clear message. See the [module README](../modules/vpc/README.md#validation) for the full list.

### Kubernetes subnet tags

EKS and the AWS Load Balancer Controller find subnets by tag. To prepare this VPC for a cluster, set:

```hcl
public_subnet_tags  = { "kubernetes.io/role/elb" = "1" }
private_subnet_tags = { "kubernetes.io/role/internal-elb" = "1" }
```

The module always sets `Name` and `Tier` on subnets itself, so those two keys cannot be overridden.

## Usage

```bash
cp terraform.tfvars.example terraform.tfvars   # then edit it
terraform init
terraform plan
terraform apply
```

Read the outputs, then clean up:

```bash
terraform output
terraform destroy
```

## Outputs

| Name | Description |
| --- | --- |
| `vpc_id` | VPC ID |
| `vpc_cidr_block` | IPv4 CIDR of the VPC |
| `azs` | AZs used to place subnets |
| `public_subnet_ids` | Public subnet IDs, ordered by AZ name |
| `private_subnet_ids` | Private subnet IDs, ordered by AZ name |

The module has more outputs (route tables, NAT Gateway IDs and public IPs, endpoint IDs). Add them to [`outputs.tf`](outputs.tf) if you need them.

## Cost

The VPC, subnets, route tables, Internet Gateway and gateway endpoints are free. The **NAT Gateway is not**: each one costs roughly $30+ per month plus data processing, and its Elastic IP is billed too.

| `nat_gateway_mode` | NAT Gateways | Cost |
| --- | --- | --- |
| `none` | 0 | Free. Private subnets have no internet access (S3 and DynamoDB still work through the endpoints) |
| `single` (default) | 1 | About one NAT Gateway |
| `per_az` | one per public subnet | Multiplied by the number of public subnets |

Use `none` if you only want to look at the layout, and always run `terraform destroy` when you are done.

## Tests

```bash
terraform init -backend=false
terraform test
```

The tests in [`tests/wiring.tftest.hcl`](tests/wiring.tftest.hcl) check that each variable reaches the module (CIDR, AZs, NAT mode and both endpoint toggles) and that the outputs come back. They also check that `region` accepts real region names and rejects typos, uppercase, empty values and AZ names. They use a mocked AWS provider, so no credentials are needed and nothing is created.

The module's validation rules and subnet tags are tested in the module itself ([`../modules/vpc/tests`](../modules/vpc/tests/)), because a root test cannot expect a failure inside a module or read the module's subnet tags.

## Notes

- If you change `region`, change `azs` too, or leave `azs` empty.
- Subnet `i` is placed in AZ `i`, so list the CIDRs in the same order as the AZs.
- The example creates no compute. Launch instances or a cluster into `private_subnet_ids` from another configuration.
