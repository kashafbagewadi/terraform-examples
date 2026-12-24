# Multiple EC2 instances with `for_each`

A root configuration that calls the [`ec2-instance`](../modules/ec2-instance/) module with `for_each` to create three instances (`webserver-one`, `webserver-two`, `webserver-three`) from one module definition. State is stored remotely in S3 with DynamoDB locking.

## What it demonstrates

- Calling a local module
- `for_each` over a set of strings, using `each.key` to name each instance
- An S3 remote backend with state locking ([`backend.tf`](backend.tf))

## Prerequisites

- Terraform `>= 1.15`
- AWS credentials configured locally
- The remote backend created first: see [`../remote-backend`](../remote-backend/)

## Variables

All variables are optional and validated. Copy [`terraform.tfvars.example`](terraform.tfvars.example) to `terraform.tfvars` to override them.

| Name | Default | Description |
| --- | --- | --- |
| `region` | `us-east-1` | AWS region |
| `instance_names` | `["one", "two", "three"]` | One instance is created per entry, named `webserver-<entry>` |
| `ami` | `ami-03bb220679d2049ac` | AMI ID (region-specific) |
| `instance_type` | `t3.micro` | EC2 instance type |
| `env` | `dev` | Value of the `Environment` tag |

## Usage

1. Create the backend (one time): follow [`../remote-backend/README.md`](../remote-backend/README.md).
2. Open [`backend.tf`](backend.tf) and replace `ACCOUNT_ID` with your AWS account ID.
3. Deploy:

```bash
terraform init
terraform plan
terraform apply
```

4. Clean up:

```bash
terraform destroy
```

## Tests

```bash
terraform init -backend=false
terraform test
```

The tests in [`tests/validation.tftest.hcl`](tests/validation.tftest.hcl) check that one instance is created per name and that every variable rejects bad values. They use a mocked AWS provider, so no credentials are needed and nothing is created.

## Notes

- AMI IDs are region-specific. If you change `region`, change `ami` too.
- `region` only affects the provider. The backend region in `backend.tf` is hardcoded.
- Cost: three `t3.micro` instances. Destroy them when you are done.
