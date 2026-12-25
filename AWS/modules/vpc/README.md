# VPC module

A reusable module that builds a VPC with public and private subnets across Availability Zones, an Internet Gateway, optional NAT Gateways and the route tables that connect them.

```text
                    Internet
                       |
               Internet Gateway
                       |
        +--------------+--------------+
        |  public route table (0.0.0.0/0 -> IGW)
   public subnet AZ-a        public subnet AZ-b      <- NAT Gateway(s) live here
        |                         |
   NAT (single or per AZ)         |
        |                         |
  private route table(s) (0.0.0.0/0 -> NAT)
   private subnet AZ-a       private subnet AZ-b
```

## What it creates

| Resource | Notes |
| --- | --- |
| `aws_vpc` | DNS support and DNS hostnames enabled |
| `aws_subnet` (public) | One per CIDR in `public_subnet_cidrs`, keyed by AZ name, public IPs on launch |
| `aws_subnet` (private) | One per CIDR in `private_subnet_cidrs`, keyed by AZ name |
| `aws_internet_gateway` | One per VPC |
| `aws_route_table` and `aws_route` (public) | One shared table with a default route to the IGW |
| `aws_route_table` and `aws_route` (private) | One table per private subnet, so each can use the NAT in its own AZ |
| `aws_eip` and `aws_nat_gateway` | None, one, or one per public subnet, depending on `nat_gateway_mode` |
| `aws_vpc_endpoint` and associations | Free **S3** and **DynamoDB** gateway endpoints attached to every private route table (both on by default) |
| `aws_default_security_group` | Adopted with **no rules**, so nothing is allowed by accident |

## Usage

```hcl
module "vpc" {
  source = "../modules/vpc"

  name     = "demo"
  vpc_cidr = "10.0.0.0/16"

  public_subnet_cidrs  = ["10.0.0.0/24", "10.0.1.0/24"]
  private_subnet_cidrs = ["10.0.10.0/24", "10.0.11.0/24"]

  nat_gateway_mode = "single"

  tags = {
    Project = "demo"
  }
}
```

Subnet `i` is placed in AZ `i`. With `azs` empty, the AZs are the available ones in the provider's region, in alphabetical order (`us-east-1a`, `us-east-1b`, ...). Pass `azs` to choose them.

## NAT Gateway modes

| `nat_gateway_mode` | NAT Gateways | Private internet access | Use for |
| --- | --- | --- | --- |
| `none` | 0 | No | Private-only workloads, or the lowest cost |
| `single` (default) | 1, in the first public AZ | Yes, all via one NAT | Demos, dev and test |
| `per_az` | 1 per public subnet | Yes, each AZ uses its own NAT | Production: an AZ outage does not cut off the other AZs |

> **Cost:** each NAT Gateway costs roughly $30+ per month plus data processing charges, and each Elastic IP is billed too. `single` is cheapest. Destroy test environments when you are done.

## Inputs

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `name` | `string` | required | Name prefix for all resources. 2-32 characters: letters, digits and hyphens, starting and ending with a letter or digit |
| `vpc_cidr` | `string` | required | IPv4 CIDR of the VPC, between /16 and /28 |
| `public_subnet_cidrs` | `list(string)` | required | CIDRs of the public subnets, one per AZ |
| `private_subnet_cidrs` | `list(string)` | required | CIDRs of the private subnets, one per AZ |
| `azs` | `list(string)` | `[]` | AZ names. Empty means the region's available AZs |
| `nat_gateway_mode` | `string` | `"single"` | `none`, `single` or `per_az` |
| `enable_s3_gateway_endpoint` | `bool` | `true` | Create the S3 gateway endpoint for the private subnets |
| `enable_dynamodb_gateway_endpoint` | `bool` | `true` | Create the DynamoDB gateway endpoint for the private subnets |
| `tags` | `map(string)` | `{}` | Tags added to every taggable resource |
| `public_subnet_tags` | `map(string)` | `{}` | Extra tags for the public subnets only. Wins over `tags` on the same key. `Name` and `Tier` cannot be overridden |
| `private_subnet_tags` | `map(string)` | `{}` | Extra tags for the private subnets only. Wins over `tags` on the same key. `Name` and `Tier` cannot be overridden |

## Subnet tags

Some tools discover subnets by tag. EKS and the AWS Load Balancer Controller, for example, look for `kubernetes.io/role/elb` on public subnets and `kubernetes.io/role/internal-elb` on private ones. Public and private subnets need different tags, so the module takes one map for each tier:

```hcl
module "vpc" {
  source = "../modules/vpc"
  # ...

  public_subnet_tags  = { "kubernetes.io/role/elb" = "1" }
  private_subnet_tags = { "kubernetes.io/role/internal-elb" = "1" }
}
```

Tags are merged from general to specific, and the last one wins: `tags`, then `public_subnet_tags` or `private_subnet_tags`, then the module's own `Name` and `Tier`. A cluster-specific tag such as `kubernetes.io/cluster/<name>` also goes here, because the module cannot know the cluster name.

## Outputs

| Name | Description |
| --- | --- |
| `vpc_id` | VPC ID |
| `vpc_cidr_block` | IPv4 CIDR of the VPC |
| `azs` | AZs used to place subnets |
| `public_subnet_ids` | Public subnet IDs, ordered by AZ name |
| `private_subnet_ids` | Private subnet IDs, ordered by AZ name |
| `public_route_table_id` | Public route table ID |
| `private_route_table_ids` | Private route table IDs, keyed by AZ |
| `internet_gateway_id` | Internet Gateway ID |
| `nat_gateway_ids` | NAT Gateway IDs, keyed by AZ |
| `nat_public_ips` | NAT public IPs, keyed by AZ (useful for allow-lists) |
| `s3_gateway_endpoint_id` | S3 gateway endpoint ID, or `null` when not created |
| `dynamodb_gateway_endpoint_id` | DynamoDB gateway endpoint ID, or `null` when not created |
| `default_security_group_id` | ID of the VPC's default security group |

## Gateway endpoints (S3 and DynamoDB)

A gateway endpoint adds a route for a service's address range to each private route table, so traffic to that service in the same region stays on the AWS network. S3 and DynamoDB are the only two services that offer gateway endpoints, and the module can create both.

- **They are free.** There is no hourly or data charge for gateway endpoints.
- **They lower NAT cost.** S3 and DynamoDB traffic no longer counts toward NAT Gateway data processing.
- **They keep both services reachable with `nat_gateway_mode = "none"`.** Private-only workloads can still use S3 and DynamoDB.
- **They only cover the same region.** Other AWS services need interface endpoints, which are billed. The module does not create those.
- **They are skipped** when there are no private subnets, because there would be nothing to attach them to.

Turn them off individually with `enable_s3_gateway_endpoint = false` and `enable_dynamodb_gateway_endpoint = false`.

Both endpoints come from one `for_each` resource, `aws_vpc_endpoint.gateway`, keyed by service name (`s3`, `dynamodb`). Route table attachments are keyed by `service/AZ`, for example `s3/us-east-1a`.

## Validation

Mistakes fail at plan time with a clear message.

**Variable validation** (checks one input at a time):
- `name` format and length
- `vpc_cidr` is a valid IPv4 CIDR between /16 and /28
- every subnet CIDR is valid, between /16 and /28, and inside `vpc_cidr`
- `azs` entries look like AZ names, with no duplicates
- `nat_gateway_mode` is one of the three allowed values

**Preconditions** on `aws_vpc.this` (checks that combine inputs, or need the AZ list from AWS):
- no subnet CIDRs overlap or repeat, across public and private
- there are no more subnets than AZs
- NAT modes other than `none` have at least one public subnet
- `per_az` has a public subnet in every AZ that has a private subnet

## Tests

```bash
terraform init -backend=false
terraform test
```

The tests in [`tests/validation.tftest.hcl`](tests/validation.tftest.hcl) check the subnet and AZ layout, tags (including the per-tier subnet tags and their precedence), all three NAT modes, the S3 and DynamoDB endpoints, and every validation rule above. They use a mocked AWS provider, so no credentials are needed and nothing is created.

## Requirements

| Name | Version |
| --- | --- |
| Terraform | `>= 1.15` |
| AWS provider | `~> 6.0` |

The module does not configure a provider. The caller supplies it.

## Not included (yet)

IPv6, VPC flow logs, interface endpoints, custom endpoint policies, custom network ACLs and database subnets.
