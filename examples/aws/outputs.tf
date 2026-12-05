output "instance_ids" {
  description = "EC2 instance IDs."
  value       = module.piap_node.instance_ids
}

output "node_names" {
  description = "Names shown in My computers."
  value       = module.piap_node.node_names
}

output "image" {
  description = "Image the VMs run."
  value       = module.piap_node.image
}

output "token_secret_arn" {
  description = "Secrets Manager secret with the token."
  value       = module.piap_node.token_secret_arn
}

output "helm_release" {
  description = "Helm release, when EKS is enabled."
  value       = module.piap_node.helm_release
}
