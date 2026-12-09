# Terraform AWS Lab — Design

Date: 2026-12-08 · Status: approved by Faith

## Why
A public portfolio repo that proves infrastructure-as-code skill to help desk, cloud and junior DevOps recruiters. First project of a one-per-month build roadmap. Faith is learning as they go, so the code must stay small and readable, with plain comments.

## Goals
- Clean Terraform: modules, variables, outputs, remote state.
- A small real AWS network plus one web server, costing close to nothing.
- README: architecture diagram, setup, cost notes, teardown, what I learned.
- GitHub Actions CI: `terraform fmt -check`, `terraform validate`, `tflint`.
- One or two resume bullets.

## Non-goals
- No NAT Gateway, load balancer, RDS, EKS, or custom domain (cost and scope).
- No multi-environment setup (dev/stage/prod).
- No CI that runs `plan` or `apply` against AWS (CI needs no AWS credentials).

## Anti-goals (failure even if it works)
- Any surprise bill. Any secret committed. Code too clever for Faith to explain in an interview.

## Constraints
- AWS free tier / near-zero cost. Budget alarm required. Teardown steps required.
- Claude never runs `terraform apply` or `destroy` without Faith's explicit OK.
- Faith handles AWS account, credentials and keys. Nothing secret in the repo.
- Commit and push only when Faith asks.

## Approaches considered
- **A. VPC + EC2 web server (picked).** Shows networking, security groups, IAM, SSM. Server is the only hourly cost, so it is off by default.
- B. S3 + CloudFront static site. Cheapest, but common and thin for DevOps.
- C. API Gateway + Lambda + DynamoDB. Near-free, weaker networking story.

Faith picked A with a near-zero-cost requirement.

## Design
Layout:
```
bootstrap/          # one-time: S3 bucket for remote state (local state)
envs/lab/           # the root config: wires modules, S3 backend
modules/network/    # VPC, 1 public + 1 private subnet, IGW, route tables
modules/web_server/ # EC2 t3.micro, SG, IAM role for SSM, nginx via user_data
modules/budget/     # AWS Budget with email alerts
.github/workflows/  # terraform fmt / validate / tflint
```
- **Remote state:** S3 bucket (versioned, encrypted, public access blocked) made by `bootstrap/`. `envs/lab` uses the S3 backend with S3-native locking (`use_lockfile`), no DynamoDB.
- **Network:** VPC 10.0.0.0/16, public subnet 10.0.1.0/24, private subnet 10.0.2.0/24 (shows the pattern; nothing runs there). No NAT.
- **Server toggle:** `enable_web_server` (bool, default `false`). The network and budget can stay up for free; the server is turned on only to demo.
- **Server access:** SSM Session Manager via an instance profile. No SSH key, no port 22. Security group allows HTTP 80 from `allowed_http_cidr` (Faith's IP) only. IMDSv2 required, root volume encrypted.
- **Budget:** monthly cost budget, default limit $1, email alerts at 50% and 100% actual and 100% forecast. Email is a variable set in an untracked `terraform.tfvars`.
- **Tags:** provider `default_tags` (Project, ManagedBy=Terraform, Owner).
- **CI:** runs on push and PR. `fmt -check -recursive`, `init -backend=false` + `validate` per root, `tflint --recursive`.

## Left to the builder (Claude's calls)
- Pin Terraform `>= 1.10` (needed for `use_lockfile`) and AWS provider `~> 6.0`.
- AMI looked up via SSM public parameter for Amazon Linux 2023.
- README diagram as Mermaid (GitHub renders it; no image tooling).
- `.gitignore` covers `.terraform/`, `*.tfstate*`, `*.tfvars` (keep `*.tfvars.example`).
- Region default `us-east-1`.
