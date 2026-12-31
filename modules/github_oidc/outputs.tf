output "role_arn" {
  description = "Put this in the GitHub secret AWS_PLAN_ROLE_ARN."
  value       = aws_iam_role.plan.arn
}
