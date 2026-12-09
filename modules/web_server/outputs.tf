output "instance_id" {
  description = "Server ID, or null when the server is off."
  value       = one(aws_instance.this[*].id)
}

output "public_url" {
  description = "Web page URL, or null when the server is off."
  value       = var.enabled ? "http://${one(aws_instance.this[*].public_ip)}" : null
}
