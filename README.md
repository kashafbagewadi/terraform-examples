# Terraform Examples

Hands-on, reusable Terraform examples for **AWS**. Each example is self-contained, so you can read it, run it and adapt it to your own infrastructure. The repository is aimed at beginners learning Terraform, and at practitioners who want a quick reference for common patterns.

## What you will find here

| Example | Concepts covered | Location |
| --- | --- | --- |
| **Reusable EC2 module** | Modules, `for_each`, input variables, outputs, tagging | [`AWS/`](AWS/) |
| **Remote state backend** | S3 backend, DynamoDB state locking, bootstrap pattern | [`AWS/remote-backend/`](AWS/remote-backend/) and [`AWS/backend.tf`](AWS/backend.tf) |
| **FastAPI app on EC2** | VPC networking, security groups, key pairs, SSM AMI lookup, `file` and `remote-exec` provisioners, systemd | [`python-fastAPI-app-on-ec2-terraform/`](python-fastAPI-app-on-ec2-terraform/) |

## Repository structure

```text
.
├── AWS/
│   ├── main.tf                         # Root config: provider + module calls (for_each)
│   ├── backend.tf                      # S3 remote backend (bucket + DynamoDB lock table)
│   ├── remote-backend/                 # One-time bootstrap: creates the state bucket and lock table
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   └── modules/
│       └── ec2-instance/               # Reusable EC2 module
│           ├── main.tf                 # EC2 instance
│           ├── variables.tf            # Module inputs (ami, instance_type, name, env)
│           ├── outputs.tf              # Public IP address output
│           └── terraform.tf            # Terraform and provider version constraints
└── python-fastAPI-app-on-ec2-terraform/
    ├── main.tf                         # VPC, subnet, IGW, route table, SG, key pair, EC2 + provisioners
    ├── variables.tf                    # CIDRs, availability zone, allowed SSH IP, instance type
    ├── output.tf                       # Public API endpoint URL
    └── app.py                          # Minimal FastAPI application
```

## Examples

### 1. Reusable Amazon EC2 module (`AWS/`)

A small, composable module for launching EC2 instances.

- Launches an EC2 instance with a **public IP address** enabled.
- Uses a **`for_each` loop** in the root configuration to create **three instances** (`webserver-one`, `webserver-two`, `webserver-three`) from a single module definition.
- Applies consistent **`Name` and `Environment` tags** from input variables.
- Exposes the instance's **public IP address** as a module output.

#### Remote state (S3 + DynamoDB)

The root configuration stores its state remotely in S3 with DynamoDB locking. Terraform needs the backend to exist *before* it can use it, so the backend resources live in a separate bootstrap configuration, [`AWS/remote-backend/`](AWS/remote-backend/):

- An **S3 bucket** with versioning, server-side encryption, public access blocked and `prevent_destroy`. The name includes your AWS account ID, so it is globally unique.
- A **DynamoDB lock table** (`PAY_PER_REQUEST`) to prevent concurrent state changes.

Set it up once:

```bash
cd AWS/remote-backend
terraform init && terraform apply     # uses local state
terraform output bucket_name          # copy this value
```

Then put that bucket name in [`AWS/backend.tf`](AWS/backend.tf), replacing `ACCOUNT_ID`. Backend blocks cannot use variables, so the values are hardcoded. After that, `terraform init` in `AWS/` will use the S3 backend.

### 2. Deploy a Python FastAPI app on EC2 (`python-fastAPI-app-on-ec2-terraform/`)

An end-to-end example that builds the network, launches a server and deploys an application, all from Terraform.

- **Networking:** VPC, public subnet, Internet Gateway, route table and association.
- **Security:** a security group that allows HTTP (80) from anywhere and SSH (22) only from your IP.
- **Compute:** an Ubuntu 24.04 EC2 instance. The AMI ID is resolved at plan time from the official **Canonical SSM parameter**, so it never goes stale.
- **Access:** an EC2 key pair created from your local SSH public key.
- **Provisioning:** Terraform **provisioners** copy the app to the instance, install Python and a virtual environment, and register the app as a **systemd service**. The service starts on boot and restarts on failure.
- **Application:** a minimal FastAPI app with a `GET /` endpoint, served by Uvicorn on port 80.
- **Output:** the `api-endpoint` URL of the running API.

## Prerequisites

- [Terraform](https://developer.hashicorp.com/terraform/install) **>= 1.15**
- An **AWS account** and credentials configured locally (for example `aws configure` or environment variables)
- An SSH key pair at `~/.ssh/id_rsa` and `~/.ssh/id_rsa.pub`. This is required by the FastAPI example only, and the key must have no passphrase. You can change the paths in `main.tf`.

## Quick start

Run the commands from the directory of the example you want.

```bash
cd python-fastAPI-app-on-ec2-terraform   # or: cd AWS (set up the remote backend first, see above)

terraform init
terraform validate
terraform plan
terraform apply
```

For the FastAPI example, set your own IP first so SSH is restricted to you:

```bash
terraform apply -var 'myIP=203.0.113.5/32'
```

When it finishes, test the API:

```bash
curl "$(terraform output -raw api-endpoint)"
# {"message":"Hello from  FastAPI!!!"}
```

Clean up when you are done:

```bash
terraform destroy
```

> **Cost warning:** these examples create real AWS resources (EC2, VPC components, S3 and DynamoDB) that can incur charges. Always review `terraform plan` before applying, and run `terraform destroy` when finished.

## Security notes

- Never commit state files or `*.tfvars`. They can contain secrets, and the included [`.gitignore`](.gitignore) excludes them along with `.terraform/` directories.
- Replace the placeholder `myIP` value with your own `/32` address. Do not leave SSH open to `0.0.0.0/0`.
- Provider lock files (`.terraform.lock.hcl`) are committed on purpose to pin provider versions.

## Contributing

Suggestions and improvements are welcome. Open an issue or pull request with a clear description of the change.

## Resources

- [Terraform documentation](https://developer.hashicorp.com/terraform/docs)
- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [FastAPI documentation](https://fastapi.tiangolo.com/)
