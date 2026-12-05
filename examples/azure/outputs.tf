output "vm_ids" {
  description = "Virtual machine IDs."
  value       = module.piap_node.vm_ids
}

output "node_names" {
  description = "Names shown in My computers."
  value       = module.piap_node.node_names
}

output "image" {
  description = "Image the VMs run."
  value       = module.piap_node.image
}

output "key_vault_id" {
  description = "Key Vault with the token."
  value       = module.piap_node.key_vault_id
}

output "helm_release" {
  description = "Helm release, when AKS is enabled."
  value       = module.piap_node.helm_release
}
