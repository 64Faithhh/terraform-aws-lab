output "state_bucket_name" {
  description = "Put this in envs/lab/backend.hcl as the bucket name."
  value       = aws_s3_bucket.state.id
}

output "region" {
  description = "Region of the state bucket (also goes in backend.hcl)."
  value       = var.region
}
