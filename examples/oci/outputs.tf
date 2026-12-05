output "instance_ids" {
  description = "Compute instance OCIDs."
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

output "token_secret_id" {
  description = "Vault secret with the token."
  value       = module.piap_node.token_secret_id
}

output "helm_release" {
  description = "Helm release, when OKE is enabled."
  value       = module.piap_node.helm_release
}
