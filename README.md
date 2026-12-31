# terraform-aws-lab

[![terraform-ci](https://github.com/64Faithhh/terraform-aws-lab/actions/workflows/terraform-ci.yml/badge.svg)](https://github.com/64Faithhh/terraform-aws-lab/actions/workflows/terraform-ci.yml)

A small, real AWS environment built entirely with Terraform: a VPC with public and private subnets, a locked-down web server you can switch on and off, remote state in S3, and a budget alarm. It is designed to cost **close to $0**.

## What it builds

```mermaid
flowchart LR
  user([You, from your IP only]) -- HTTP :80 --> igw[Internet Gateway]
  subgraph aws[AWS account - us-east-2]
    subgraph vpc[VPC 10.0.0.0/16]
      igw --> pub
      subgraph pub[Public subnet 10.0.1.0/24]
        ec2["EC2 t3.micro + nginx<br/>(off by default)"]
      end
      subgraph priv[Private subnet 10.0.2.0/24]
        none[no internet route]
      end
    end
    ssm[Systems Manager<br/>Session Manager] -. shell, no SSH .-> ec2
    s3[(S3 state bucket<br/>versioned + encrypted)]
    budget[AWS Budget $1/mo<br/>email at 50% / 100%]
  end
  tf[Terraform] -- state + lock file --> s3
```

| Piece | Why it's built this way |
|---|---|
| **Remote state in S3** | Terraform's record of what it built lives in a versioned, encrypted, private bucket with S3-native locking (`use_lockfile`). No DynamoDB table needed. |
| **VPC, no NAT Gateway** | A public and a private subnet show the standard pattern. A NAT Gateway would cost ~$32/month, so the private subnet has no internet route at all. |
| **Web server toggle** | `enable_web_server = false` by default. The network, firewall and IAM role are free to keep. Only the server costs money, and only while it's on. |
| **No SSH** | No key pair, no port 22. You get a shell through SSM Session Manager using an IAM role. The firewall allows only HTTP from your own IP. IMDSv2 is required and the disk is encrypted. |
| **Budget alarm** | Emails at 50% and 100% of a $1 monthly budget, plus a forecast warning. |
| **Tests + CI** | `terraform test` with a mocked AWS provider proves the server is off by default, only port 80 is open, and bad input is rejected. GitHub Actions runs fmt, validate, tests, tflint and a Checkov security scan on every push. |

## Screenshots

Deployed to a real AWS account (us-east-2) on 2026-12-08, then the server was switched off again.

| Web page, served by nginx on EC2 | Shell through Session Manager (no SSH, no port 22) |
|---|---|
| ![Web page](docs/screenshots/web-page.png) | ![SSM session](docs/screenshots/ssm-session.png) |

![Budget: $1.00 limit, $0.00 used](docs/screenshots/budget.png)

Whole demo, server included, cost **$0.00** this month. Launching the EC2 instance and setting up the budget also completed two AWS credit activities (+$40 in credits):

![Cost and usage: $0.00 this month, 2 credit activities completed](docs/screenshots/cost-and-credits.png)

## Repo layout

```
bootstrap/            one-time: creates the S3 state bucket (local state)
envs/lab/             the lab itself: wires the modules, uses the S3 backend
modules/network/      VPC, subnets, internet gateway, route tables
modules/web_server/   EC2 + security group + SSM role (toggle with `enabled`)
modules/budget/       monthly cost budget with email alerts
modules/github_oidc/  read-only AWS role that GitHub Actions logs in to (OIDC)
.github/workflows/    CI: fmt, validate, test, tflint, Checkov; plan on pull requests
```

## Prerequisites

- An AWS account. Use an IAM user or IAM Identity Center login, **not the root user**.
- [Terraform](https://developer.hashicorp.com/terraform/install) >= 1.10 and [tflint](https://github.com/terraform-linters/tflint)
- [AWS CLI v2](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html), signed in (`aws configure` or `aws sso login`). Check with `aws sts get-caller-identity`.
- Optional: the [Session Manager plugin](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html) to connect from your terminal. You can also connect from the EC2 console.

Never put access keys in this repo. `*.tfvars` and `backend.hcl` are git-ignored.

## Setup

```bash
# 1. Create the state bucket (one time)
terraform -chdir=bootstrap init
terraform -chdir=bootstrap apply
terraform -chdir=bootstrap output        # note state_bucket_name
# bootstrap/terraform.tfstate stays on your PC (git-ignored). Keep it: you need it for teardown.

# 2. Point the lab at that bucket
cp envs/lab/backend.hcl.example envs/lab/backend.hcl          # fill in bucket name
cp envs/lab/terraform.tfvars.example envs/lab/terraform.tfvars  # fill in email, IP, owner

# 3. Build the network + budget (server stays off)
terraform -chdir=envs/lab init -backend-config=backend.hcl
terraform -chdir=envs/lab plan
terraform -chdir=envs/lab apply
```

If AWS sends a confirmation email for the budget alerts, click it.

## Demo the web server

```bash
# Turn it on (set enable_web_server = true in terraform.tfvars), then:
terraform -chdir=envs/lab apply
terraform -chdir=envs/lab output web_url               # open it (wait ~1 minute for boot)
terraform -chdir=envs/lab output ssm_connect_command   # shell in, no SSH key

# Take your screenshots, then turn it off again (enable_web_server = false):
terraform -chdir=envs/lab apply
```

## Cost

Prices are us-east-2 on-demand and change over time. New AWS accounts get free-tier credits, which cover all of this.

| Resource | When it costs | Roughly |
|---|---|---|
| VPC, subnets, route tables, internet gateway, security group, IAM | never | $0 |
| AWS Budget | first 2 budgets per account are free | $0 |
| S3 state bucket | a few KB stored | < $0.01 / month |
| EC2 t3.micro | only while `enable_web_server = true` | ~$0.0104 / hour |
| Public IPv4 address | only while the server is on | $0.005 / hour |
| 8 GB gp3 disk | only while the server exists | ~$0.001 / hour |

A one-hour demo costs about **2 cents**. Left on all month it would be about $12, which is why the default is off and the budget alarm exists.

## Teardown

Destroy the lab first, then the state bucket:

```bash
terraform -chdir=envs/lab destroy     # removes server, network, budget
terraform -chdir=bootstrap destroy    # removes the state bucket (and stored state)
```

Then check the AWS Billing console the next day. Look under **Bills** and **Cost Explorer**, and confirm nothing tagged `Project = terraform-aws-lab` is left in **Resource Groups > Tag Editor**.

## Run the checks locally

```bash
terraform fmt -check -recursive
for d in modules/*; do terraform -chdir=$d init -backend=false && terraform -chdir=$d test; done
tflint --init && tflint --recursive
checkov -d . --framework terraform    # pip install checkov
```

## Plan on pull requests

Every pull request gets a comment with the `terraform plan` for `envs/lab`, so you can see what would change before you merge.

- **No AWS keys in GitHub.** The workflow logs in with OIDC. GitHub gives the run a short-lived signed token, and AWS swaps it for credentials that last 1 hour at most.
- **Read-only role.** `modules/github_oidc` (applied from `bootstrap/`) makes a role that can only read the lab's resources and state. Plan runs with `-lock=false` because the role can't even write a lock file. A test fails if any write action sneaks into the policy.
- **Locked to this repo.** The trust policy accepts only `pull_request` tokens from this repo, using GitHub's ID-based subject (`owner@ID/repo@ID`), so a renamed or re-created repo with the same name can't log in. Pull requests from forks are skipped.
- **Private values stay hidden.** `alert_email` and `allowed_http_cidr` are marked `sensitive`, so the public comment shows `(sensitive value)`.

Repository secrets it needs (Settings > Secrets and variables > Actions): `AWS_PLAN_ROLE_ARN` (from `terraform -chdir=bootstrap output github_plan_role_arn`), `TF_STATE_BUCKET`, `TF_VAR_OWNER`, `TF_VAR_ALERT_EMAIL`, `TF_VAR_ALLOWED_HTTP_CIDR`.

## Security scan

CI runs [Checkov](https://www.checkov.io/) on every push. It reads the Terraform files (no AWS access) and fails the build on risky settings. Two findings were fixed:

- The VPC's default security group now has no rules (`aws_default_security_group`).
- The state bucket has a lifecycle rule: old state versions are cleaned up after 90 days (newest 10 kept), and half-finished uploads after 7.

The rest are skipped on purpose, each with an inline `checkov:skip` comment:

| Check | What it wants | Why skipped |
|---|---|---|
| CKV_AWS_130 | No public IPs on subnets | The public subnet is meant for the web server. A NAT or load balancer would cost money. |
| CKV_AWS_394 | Pin AZs by zone ID | The lab uses one AZ. Pinning a zone ID would hard-code the Region. |
| CKV2_AWS_11 | VPC flow logs | Log storage costs money. |
| CKV_AWS_18 | S3 access logging | Needs a second bucket. Overkill for a one-person lab. |
| CKV_AWS_144 | S3 cross-Region replication | Not allowed: this AWS project uses one Region. |
| CKV_AWS_145 | KMS encryption on S3 | AES256 already encrypts at rest. A KMS key adds cost and key admin. |
| CKV2_AWS_62 | S3 event notifications | Nothing listens for bucket events. |
| CKV_AWS_355 | No `"*"` resource in IAM policies | Only `ec2:Describe*` (read-only) uses it. EC2 Describe calls can't be limited to single resources. |

## What I learned

- **Bootstrapping remote state.** The bucket that stores state can't be managed by the state it stores, so it gets its own small config with local state.
- **Designing for cost.** Leaving out the NAT Gateway and making the server a toggle (`count = var.enabled ? 1 : 0`) keeps the always-on part of the lab free.
- **Security by default.** No SSH or key pairs: SSM Session Manager with a least-privilege IAM role, HTTP from one IP only, IMDSv2 required, encrypted disk, private state bucket.
- **Testing infrastructure without a cloud bill.** `terraform test` with `mock_provider` checks the rules that matter (server off by default, only port 80, input validation) in seconds, for free, in CI.
- **Modules and interfaces.** Small modules with clear inputs and outputs, wired together in one root, with validation that gives readable errors instead of AWS errors.
