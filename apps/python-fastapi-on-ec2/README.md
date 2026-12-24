# Deploy a Python FastAPI app on EC2 with Terraform

Builds the network, launches an Ubuntu server and deploys a FastAPI application, all from Terraform using provisioners.

```text
Internet ──▶ Internet Gateway ──▶ Public subnet ──▶ EC2 (Ubuntu 24.04)
                                                      └─ systemd: uvicorn app:app on :80
```

## What it creates

| Resource | Purpose |
| --- | --- |
| VPC, public subnet, Internet Gateway, route table + association | Network with a route to the internet |
| Security group | HTTP (80) from anywhere, SSH (22) only from `myIP` |
| EC2 key pair | Created from your local SSH public key |
| EC2 instance | Ubuntu 24.04, AMI resolved from the Canonical SSM parameter |
| Provisioners | Copy `app.py` and a systemd unit, install Python and a virtualenv, start the service |

The app ([`app.py`](app.py)) is a single `GET /` endpoint that returns a JSON greeting.

## Prerequisites

- Terraform `>= 1.15`
- AWS credentials configured locally
- An RSA SSH key pair at `~/.ssh/id_rsa` and `~/.ssh/id_rsa.pub`, **without a passphrase**. To use another key, change both `file()` paths in `main.tf`.

## Variables

| Name | Default | Description |
| --- | --- | --- |
| `myIP` | none (required) | Your public IP in CIDR form, for example `203.0.113.5/32`. Only this address can SSH in. Rejects invalid CIDRs and `0.0.0.0/0` |
| `vpc-cidr` | `10.0.0.0/16` | VPC CIDR block |
| `subnet-cidr` | `10.0.0.0/24` | Public subnet CIDR block (must be inside `vpc-cidr`) |
| `az` | `us-east-1a` | Availability zone |
| `instance_type` | `t3.micro` | EC2 instance type |

All inputs are validated, so a bad value fails at plan time with a clear message.

## Usage

Set your values once:

```bash
cp terraform.tfvars.example terraform.tfvars   # then edit myIP
```

```bash
terraform init
terraform plan
terraform apply

curl "$(terraform output -raw api-endpoint)"
# {"message":"Hello from  FastAPI!!!"}
```

Clean up:

```bash
terraform destroy
```

## How the deployment works

1. `file` provisioners copy `app.py` and a systemd unit to `/tmp` (the `ubuntu` user cannot write to `/opt`).
2. `remote-exec` waits for cloud-init to finish, installs `python3-venv`, moves the files into `/opt/api`, creates a virtualenv, installs `fastapi` and `uvicorn`, then enables and starts the service.
3. systemd runs uvicorn on port 80 (using `CAP_NET_BIND_SERVICE`, so no root is needed) and restarts it on failure or reboot.

## Tests

```bash
terraform init -backend=false
terraform test
```

The tests in [`tests/validation.tftest.hcl`](tests/validation.tftest.hcl) check that bad CIDRs, `0.0.0.0/0`, a subnet outside the VPC and malformed values are rejected. They use a mocked AWS provider, so no credentials are needed and nothing is created.

## Troubleshooting

- **Invalid value for variable `myIP`:** include the prefix length, for example `203.0.113.5/32`.
- **SSH times out:** check that `myIP` is your current public IP.
- **`no file exists at ~/.ssh/id_rsa.pub`:** create a key with `ssh-keygen -t rsa`, or point the `file()` calls at your key.
- **Service not responding:** `ssh ubuntu@<ip>` and run `sudo systemctl status fastapi` and `journalctl -u fastapi`.

## Notes

- Provisioners are a last resort in the Terraform documentation. They are used here to teach the mechanism. For production, prefer a pre-built image, `user_data` or a configuration management tool.
- Cost: one `t3.micro` instance plus a public IPv4 address. Destroy it when you are done.
