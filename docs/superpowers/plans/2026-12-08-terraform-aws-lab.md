# Terraform AWS Lab Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A public-ready Terraform repo that builds a near-free AWS VPC + optional EC2 web server + budget alarm, with remote state, tests, CI and a README.

**Architecture:** `bootstrap/` makes the S3 state bucket once. `envs/lab/` is the root config that uses the S3 backend and calls three small modules: `network`, `web_server` (off by default), `budget`. Each module has `terraform test` files that use a mock AWS provider, so tests need no AWS account.

**Tech Stack:** Terraform >= 1.10, AWS provider ~> 6.0, tflint (+ AWS ruleset), GitHub Actions.

**Spec:** `docs/superpowers/specs/2026-12-08-terraform-aws-lab-design.md`

## Global Constraints

- Terraform `required_version = ">= 1.10"`; AWS provider `version = "~> 6.0"`.
- Never run `terraform apply` or `destroy` without Faith's explicit OK. `plan` against AWS also waits for Faith's credentials.
- No secrets or real `*.tfvars` in git. Only `*.example` files.
- No NAT Gateway. No SSH key, no port 22.
- Region default `us-east-1`. Budget limit default `"1"` USD.
- Commit only when Faith asks (commit steps below are "stage + wait").
- Comments are short and plain: Faith is learning from this code.

## Review Focus

1. `enable_web_server` left unset → no EC2, no public IP cost. Test: `web_server` plan with `enabled = false` has 0 instances.
2. Someone opens the server to the world or adds SSH → SG must have only port 80, from `allowed_http_cidr`. Test: ingress list has one rule, port 80.
3. Bad CIDR typed in tfvars (e.g. `"my ip"`) → clear validation error, not an AWS error. Test: `expect_failures` on `var.allowed_http_cidr`.
4. Budget email missing or malformed → validation error. Test: `expect_failures` on `var.alert_email`.
5. Teardown leaves the state bucket behind and it keeps costing → README teardown covers `envs/lab` destroy then `bootstrap` destroy (`force_destroy = true` on the lab bucket so versioned objects don't block it).

---

### Task 1: Tooling and repo basics

**Files:** Create `.gitignore`, `.tflint.hcl`, `.terraform-version`

- [ ] Install with winget: `HashiCorp.Terraform`, `terraform-linters.tflint`. Verify `terraform version` (>= 1.10) and `tflint --version`.
- [ ] `.gitignore`: `.terraform/`, `*.tfstate`, `*.tfstate.*`, `*.tfvars`, `!*.tfvars.example`, `*.tfplan`, `crash.log`, `.terraform.lock.hcl` is **kept** (committed).
- [ ] `.tflint.hcl`: `plugin "terraform" { enabled = true, preset = "recommended" }` and `plugin "aws"` pinned to the current release. Run `tflint --init` → success.

### Task 2: bootstrap (state bucket)

**Files:** Create `bootstrap/{versions,main,variables,outputs}.tf`

**Interfaces:** Produces output `state_bucket_name` (string), used in `envs/lab/backend.hcl`.

- [ ] Resources: `aws_s3_bucket` (`bucket_prefix = "tf-state-${var.project}-"`, `force_destroy = true`), `aws_s3_bucket_versioning` (Enabled), `aws_s3_bucket_server_side_encryption_configuration` (AES256), `aws_s3_bucket_public_access_block` (all four true). Local state only.
- [ ] Variables: `project` (default `"terraform-aws-lab"`), `region` (default `"us-east-1"`).
- [ ] Verify: `terraform -chdir=bootstrap init -backend=false && terraform -chdir=bootstrap validate` → "Success!".

### Task 3: network module

**Files:** Create `modules/network/{main,variables,outputs}.tf`, `modules/network/tests/network.tftest.hcl`

**Interfaces:** Inputs `name` (string), `vpc_cidr` (default `"10.0.0.0/16"`), `public_subnet_cidr` (`"10.0.1.0/24"`), `private_subnet_cidr` (`"10.0.2.0/24"`). Outputs `vpc_id`, `public_subnet_id`, `private_subnet_id`.

- [ ] Write test (mock_provider "aws", `command = plan`): `run "public_subnet_gets_public_ips"` asserts `aws_subnet.public.map_public_ip_on_launch == true` and `aws_subnet.private.map_public_ip_on_launch == false`; `run "bad_cidr_rejected"` with `vpc_cidr = "nope"` and `expect_failures = [var.vpc_cidr]`.
- [ ] Run `terraform -chdir=modules/network init && terraform -chdir=modules/network test` → fails (no code).
- [ ] Implement: VPC (DNS support + hostnames on), IGW, public subnet in first AZ (`data "aws_availability_zones"`), private subnet, public route table with `0.0.0.0/0 → igw`, private route table with no internet route, two associations. CIDR validation with `can(cidrhost(...))`.
- [ ] Re-run test → all pass.

### Task 4: web_server module

**Files:** Create `modules/web_server/{main,variables,outputs,iam}.tf`, `modules/web_server/user_data.sh`, `modules/web_server/tests/web_server.tftest.hcl`

**Interfaces:** Inputs `name`, `enabled` (bool, default `false`), `vpc_id`, `subnet_id`, `allowed_http_cidr` (string, required), `instance_type` (default `"t3.micro"`). Outputs `instance_id` (string or null), `public_url` (string or null).

- [ ] Write tests (mock provider, plan): `run "off_by_default"` → `length(aws_instance.this) == 0`; `run "on_when_enabled"` (`enabled = true`) → `length(aws_instance.this) == 1`; `run "http_only"` → SG has exactly one ingress rule, `from_port == 80`, `to_port == 80`, `cidr_ipv4 == var.allowed_http_cidr`; `run "bad_cidr_rejected"` → `expect_failures = [var.allowed_http_cidr]`.
- [ ] Run tests → fail.
- [ ] Implement: SG with `aws_vpc_security_group_ingress_rule` (80 from CIDR) and egress all; IAM role (assume-role policy via `jsonencode`, ec2.amazonaws.com) + `AmazonSSMManagedInstanceCore` attachment + instance profile; AMI from `data "aws_ssm_parameter"` `/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64`; `aws_instance.this` with `count = var.enabled ? 1 : 0`, `metadata_options { http_tokens = "required" }`, encrypted gp3 root volume, `user_data` installs and starts nginx with a one-line page. SG/IAM always exist (free); only the instance is toggled.
- [ ] Re-run tests → all pass.

### Task 5: budget module

**Files:** Create `modules/budget/{main,variables,outputs}.tf`, `modules/budget/tests/budget.tftest.hcl`

**Interfaces:** Inputs `name`, `limit_usd` (string, default `"1"`), `alert_email` (string, required). Output `budget_name`.

- [ ] Write tests: `run "three_alerts"` → `length(aws_budgets_budget.this.notification) == 3`; `run "bad_email_rejected"` (`alert_email = "nope"`) → `expect_failures = [var.alert_email]`.
- [ ] Run → fail. Implement `aws_budgets_budget` COST / MONTHLY with notifications: ACTUAL 50%, ACTUAL 100%, FORECASTED 100%. Email validation regex `^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$`. Re-run → pass.

### Task 6: envs/lab root

**Files:** Create `envs/lab/{versions,providers,main,variables,outputs}.tf`, `envs/lab/backend.hcl.example`, `envs/lab/terraform.tfvars.example`

**Interfaces:** Consumes the three modules. Root variables: `region`, `project`, `owner`, `enable_web_server` (false), `allowed_http_cidr`, `alert_email`, `budget_limit_usd`. Outputs: `vpc_id`, `web_url`, `ssm_connect_command`.

- [ ] `backend "s3" { key = "lab/terraform.tfstate", encrypt = true, use_lockfile = true }` with bucket/region from `-backend-config=backend.hcl` (partial config).
- [ ] Provider `default_tags`: `Project`, `Owner`, `ManagedBy = "Terraform"`.
- [ ] Verify: `terraform -chdir=envs/lab init -backend=false && terraform -chdir=envs/lab validate` → Success.

### Task 7: CI, README, docs

**Files:** Create `.github/workflows/terraform-ci.yml`, `README.md`

- [ ] Workflow on push + pull_request: `hashicorp/setup-terraform`, `terraform fmt -check -recursive`, loop over `bootstrap envs/lab modules/*` running `init -backend=false` + `validate`, `terraform test` in each module, `terraform-linters/setup-tflint` + `tflint --init` + `tflint --recursive`. No AWS credentials used.
- [ ] README: what/why, Mermaid diagram, repo layout, prerequisites, setup (bootstrap → backend.hcl → tfvars → init/plan/apply), demo the server (toggle on, SSM connect, toggle off), cost table, teardown (lab destroy, then bootstrap destroy, then check Billing), what I learned, CI badge.

### Task 8: Final verification + resume bullets

- [ ] `terraform fmt -check -recursive` → no output; validate all roots → Success; `terraform test` in all modules → pass; `tflint --recursive` → no issues.
- [ ] Draft 1–2 resume bullets in the handoff message (not committed).
- [ ] Stage nothing until Faith asks to commit.
