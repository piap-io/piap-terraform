output "vm_ids" {
  description = "Virtual machine IDs."
  value       = azurerm_linux_virtual_machine.vm[*].id
}

output "private_ips" {
  description = "Private IPs of the VMs (port 9090 is published on 127.0.0.1 only)."
  value       = azurerm_linux_virtual_machine.vm[*].private_ip_address
}

output "node_names" {
  description = "Names shown in My computers (PIAP_NAME)."
  value       = local.node_names
}

output "image" {
  description = "Image reference the VMs run."
  value       = try(module.cloud_init[0].image, null)
}

output "variant" {
  description = "Image variant in use."
  value       = local.variant
}

output "key_vault_id" {
  description = "Key Vault holding the token secret (not its value)."
  value       = try(azurerm_key_vault.this[0].id, null)
}

output "network_security_group_id" {
  description = "NSG of the VMs (inbound denied, outbound 443 only)."
  value       = try(azurerm_network_security_group.vm[0].id, null)
}

output "aks_node_pool_id" {
  description = "ID of the AKS node pool, when created."
  value       = try(azurerm_kubernetes_cluster_node_pool.this[0].id, null)
}

output "helm_release" {
  description = "Namespace, name and status of the piap Helm release, when installed."
  value = try({
    namespace = module.chart[0].namespace
    name      = module.chart[0].release_name
    status    = module.chart[0].status
  }, null)
}
