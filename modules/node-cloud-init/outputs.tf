output "user_data" {
  description = "Rendered cloud-init document (contains no secret)."
  value       = local.rendered
}

output "user_data_base64" {
  description = "Rendered cloud-init document, base64 encoded."
  value       = base64encode(local.rendered)
}

output "image" {
  description = "Full image reference the node runs."
  value       = local.image
}
