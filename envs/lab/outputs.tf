output "vpc_id" {
  description = "ID of the lab VPC."
  value       = module.network.vpc_id
}

output "web_url" {
  description = "Open this in your browser (only while the server is on)."
  value       = module.web_server.public_url
}

output "ssm_connect_command" {
  description = "Run this to get a shell on the server, no SSH key needed."
  value = (
    module.web_server.instance_id == null
    ? "Server is off. Set enable_web_server = true to turn it on."
    : "aws ssm start-session --target ${module.web_server.instance_id} --region ${var.region}"
  )
}

output "budget_name" {
  description = "Find this budget in the AWS Billing console."
  value       = module.budget.budget_name
}
