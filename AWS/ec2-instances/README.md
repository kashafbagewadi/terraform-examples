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

## Notes

- The AMI ID in `main.tf` is region-specific. If you change the region, change the AMI too.
- Cost: three `t3.micro` instances. Destroy them when you are done.
