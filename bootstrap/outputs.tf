output "state_bucket_name" {
  description = "Put this in envs/lab/backend.hcl as the bucket name."
  value       = aws_s3_bucket.state.id
}

output "region" {
  description = "Region of the state bucket (also goes in backend.hcl)."
  value       = var.region
}

output "github_plan_role_arn" {
  description = "Put this in the GitHub secret AWS_PLAN_ROLE_ARN."
  value       = module.github_oidc.role_arn
}
