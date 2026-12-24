# Remote state backend (S3 + DynamoDB)

A one-time bootstrap configuration that creates the S3 bucket and DynamoDB table used as the remote backend by [`../ec2-instances`](../ec2-instances/).

Terraform needs its backend to exist before it can use it, so these resources live in their own configuration with **local state**.

## Resources

- **S3 bucket** named `terraform-state-<account-id>-<env>`, with versioning, AES-256 encryption, all public access blocked and `prevent_destroy`. The account ID makes the name globally unique.
- **DynamoDB table** `terraform-state-lock-table-<env>` (`PAY_PER_REQUEST`, hash key `LockID`) for state locking.

## Variables

| Name | Default | Description |
| --- | --- | --- |
| `region` | `us-east-1` | AWS region, validated as a region name |
| `env` | `dev` | Environment name used in resource names. 1-20 lowercase letters, numbers or hyphens, because it becomes part of the S3 bucket name |

## Usage

Optionally copy `terraform.tfvars.example` to `terraform.tfvars` to change the defaults.

```bash
terraform init
terraform apply
terraform output bucket_name
```

Copy the bucket name into [`../ec2-instances/backend.tf`](../ec2-instances/backend.tf). Backend blocks cannot use variables, so the value must be hardcoded there. If you change `region` or `env`, update `backend.tf` to match.

## Tests

```bash
terraform init -backend=false
terraform test
```

The tests in [`tests/validation.tftest.hcl`](tests/validation.tftest.hcl) check the generated resource names and every validation rule. They use a mocked AWS provider, so no credentials are needed and nothing is created.

## Notes

- Keep this configuration's local `terraform.tfstate` safe. It is excluded from git, and it tracks the backend itself.
- `prevent_destroy` stops `terraform destroy` from deleting the bucket. To remove it, delete that `lifecycle` block, empty the bucket (including all versions), then destroy.
