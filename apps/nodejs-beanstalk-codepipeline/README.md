# Deploy a Node.js app to Elastic Beanstalk with CodePipeline

Builds a complete CI/CD setup for a Node.js web app: push to a GitHub branch and the new code is deployed to AWS Elastic Beanstalk automatically. Everything, including the artifact bucket and the Beanstalk environment, is created by Terraform.

```text
GitHub branch ──▶ CodeConnections ──▶ CodePipeline ──▶ Elastic Beanstalk
   (your repo)       (GitHub App)      Source ▶ Deploy    (Node.js 24, one instance)
                                            │
                                            └── artifacts in a private S3 bucket
```

## What it creates

| Resource | Purpose |
| --- | --- |
| S3 bucket | Pipeline artifacts. Versioned, encrypted, all public access blocked, old objects expire after `artifact_retention_days` |
| Elastic Beanstalk application and environment | Runs your app on one EC2 instance (no load balancer), using the newest Amazon Linux 2023 Node.js platform for `node_major_version` |
| IAM roles and instance profile | One role for the EC2 instance, one service role for Beanstalk health reporting, one role for the pipeline |
| CodeConnections connection | Lets CodePipeline read your GitHub repository through the AWS Connector GitHub App |
| CodePipeline | Two stages: `Source` (GitHub) and `Deploy` (Beanstalk) |

The example uses the default VPC and creates no networking.

## Prerequisites

- Terraform `>= 1.15` and AWS credentials configured locally.
- **A GitHub repository that already exists**, with your Node.js app on the branch you name. Terraform does not create it: the GitHub provider would delete the repository on `terraform destroy` and would need a personal access token in the state, so this example leaves the repository alone.
- The repository must tell Beanstalk how to start the app, with a `Procfile` (for example `web: node server.js`) or a `start` script in `package.json`. The app must listen on `process.env.PORT`.
- A sample app that works with this example: [`kashafbagewadi/simple-web-app`](https://github.com/kashafbagewadi/simple-web-app). Fork it, or use your own.

## Variables

| Name | Default | Description |
| --- | --- | --- |
| `region` | none (required) | AWS region, for example `us-east-1` |
| `github_owner` | none (required) | GitHub user or organization that owns the repository |
| `github_repo` | none (required) | Repository name, without the owner |
| `github_branch` | `main` | Branch that triggers the pipeline |
| `name` | `web-app` | Prefix for every resource name. 3 to 30 characters: lowercase letters, digits and hyphens |
| `node_major_version` | `24` | Node.js major version of the Beanstalk platform. The newest matching platform is chosen at plan time |
| `instance_type` | `t3.micro` | EC2 instance type for the environment |
| `artifact_retention_days` | `30` | Days before pipeline artifacts expire |
| `tags` | `{}` | Extra tags for every resource that supports them |

All inputs are validated, so a bad value fails at plan time with a clear message.

## Usage

Set your values once:

```bash
cp terraform.tfvars.example terraform.tfvars   # then edit github_owner and github_repo
```

```bash
terraform init
terraform plan
terraform apply
```

### The one manual step: authorize the GitHub connection

AWS cannot authorize a GitHub connection through an API. After `apply` the connection exists but its status is `PENDING`, and Terraform prints a warning from a `check` block (it does not fail the apply).

1. In the AWS console open **Developer Tools > Settings > Connections**.
2. Select the connection (its ARN is the `github_connection_arn` output) and choose **Update pending connection**.
3. Sign in to GitHub, install the **AWS Connector for GitHub** app on the account that owns your repository, and finish.
4. Run `terraform apply` again. The warning disappears once the status is `AVAILABLE`.
5. In **CodePipeline**, open the pipeline and choose **Release change** (the first run started before the connection was authorized, so it failed at `Source`).

From then on, every push to the branch starts the pipeline.

### See the app

```bash
terraform output environment_url
```

The first environment starts with Beanstalk's sample page. After the pipeline runs once, the URL shows your app. The URL is `http`, not `https`: a single-instance environment has no load balancer to hold a certificate.

### Clean up

```bash
terraform destroy
```

Terminating the environment takes a few minutes. The artifact bucket is emptied and deleted automatically (`force_destroy`). Beanstalk also creates its own bucket named `elasticbeanstalk-<region>-<account-id>` to hold application versions. Terraform does not manage it, so it is left behind. Delete it in the console if you no longer need it.

## Cost

`apply` creates billable resources. Review `terraform plan` first.

- One `t3.micro` EC2 instance and its public IPv4 address, for as long as the environment exists. This is the main cost.
- One CodePipeline V1 pipeline: AWS lists it at $1.00 per active pipeline per month, free for the first 30 days. Check the [CodePipeline pricing page](https://aws.amazon.com/codepipeline/pricing/) for current prices.
- S3 storage for the artifacts, a few cents at most.

Elastic Beanstalk itself has no extra charge. Destroy the example when you are finished.

## Design choices

- **GitHub access uses a connection, not a token.** The older GitHub "OAuth app" source action is deprecated. The connection needs the manual step above but no secret in the code or state.
- **The pipeline role is scoped, with one deliberate exception.** The artifact bucket, the connection and `iam:PassRole` are limited to exact resources. The `DeployToElasticBeanstalk` statement uses `*` because it follows the permissions AWS documents for the Beanstalk deploy action, which touches EC2, Auto Scaling, CloudFormation and more. A test keeps every other statement free of wildcards. Narrowing the deploy statement further needs a real run to see which calls are made.
- **The pipeline is V1 on purpose.** `pipeline_type` is set explicitly, so a provider default cannot change how you are billed.
- **Names come from one variable.** The environment name, bucket name, pipeline name and connection name all derive from `name`, so two copies of the example can live in one account with different names.
- **The environment ignores `version_label`.** The pipeline deploys new versions, and Terraform must not roll the environment back to the version it created.
- **No build stage.** The app needs no compile step, so `Source` goes straight to `Deploy`. A CodeBuild stage (for example to run `npm test`) is a natural next step.

## Tests

```bash
terraform init -backend=false
terraform test
```

The tests in [`tests/`](tests/) run against a mocked AWS provider, so they need no credentials and create nothing:

- [`validation.tftest.hcl`](tests/validation.tftest.hcl): every variable accepts good values and rejects bad ones.
- [`storage.tftest.hcl`](tests/storage.tftest.hcl): bucket name, versioning, encryption, public access block and lifecycle rules.
- [`iam.tftest.hcl`](tests/iam.tftest.hcl) and [`beanstalk.tftest.hcl`](tests/beanstalk.tftest.hcl): trust policies, managed policies, platform selection and environment settings.
- [`pipeline.tftest.hcl`](tests/pipeline.tftest.hcl): stage order, the connection-based source action, that repo, branch and environment values are passed in (not hardcoded), and that the pipeline policy is scoped as described above.
- [`pending_connection.tftest.hcl`](tests/pending_connection.tftest.hcl): the `check` block fires while the connection is `PENDING`.
- [`outputs.tftest.hcl`](tests/outputs.tftest.hcl): the outputs, including that the URL is built from `cname`.

A mocked provider proves the wiring, not that AWS accepts every value. It cannot show that the connection was authorized, that the IAM roles have propagated, or that a deploy succeeds.

## Troubleshooting

- **The pipeline fails at `Source` right after `apply`:** the connection is still `PENDING`. Authorize it (see above) and choose **Release change**.
- **`Source` fails with a repository or branch error:** check `github_owner`, `github_repo` and `github_branch`, and that the AWS Connector for GitHub app can access that repository.
- **The environment shows a 502 or a health warning:** the app is not listening on `process.env.PORT`, or there is no `Procfile` or `start` script. The environment's **Logs** page has the details.
- **`Deploy` fails with an access error right after `apply`:** IAM changes can take a minute to propagate. Retry the stage.

## Notes

- The Beanstalk platform version is looked up when you plan, so a later `plan` may propose a newer platform. Pin it by choosing a `node_major_version` and reviewing the plan before you apply.
- If your app serves its whole directory as static files (as the sample app does with `express.static`), files such as `server.js` and `package.json` are downloadable. Serve a dedicated `public/` folder instead.
