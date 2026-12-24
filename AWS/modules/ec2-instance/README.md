# EC2 instance module

A small reusable module that launches a single Amazon EC2 instance with a public IP address and consistent tags.

## Usage

```hcl
module "web" {
  source = "../modules/ec2-instance"

  name          = "webserver"
  ami           = "ami-0123456789abcdef0"
  instance_type = "t3.micro"
  env           = "dev"
}
```

To create several instances from one definition, add `for_each` (see [`../../ec2-instances`](../../ec2-instances/)).

## Inputs

| Name | Type | Description |
| --- | --- | --- |
| `ami` | `string` | AMI ID for the instance |
| `instance_type` | `string` | EC2 instance type, for example `t3.micro` |
| `name` | `string` | Value of the `Name` tag |
| `env` | `string` | Value of the `Environment` tag |

All inputs are required and validated: `ami` must look like an AMI ID, `instance_type` like `t3.micro`, `name` must be 1-255 characters, and `env` must use lowercase letters, numbers and hyphens.

## Outputs

| Name | Description |
| --- | --- |
| `public-ip-address` | Public IP address of the instance |

## Tests

```bash
terraform init -backend=false
terraform test
```

The tests in [`tests/validation.tftest.hcl`](tests/validation.tftest.hcl) check the tags, the public IP and every validation rule. They use a mocked AWS provider, so no credentials are needed and nothing is created.

## Requirements

| Name | Version |
| --- | --- |
| Terraform | `>= 1.15` |
| AWS provider | `~> 6.0` |

The module does not configure a provider. The caller supplies it.
