output "instance_ids" {
  description = "Compute instance OCIDs."
  value       = oci_core_instance.vm[*].id
}

output "private_ips" {
  description = "Private IPs of the instances (port 9090 is published on 127.0.0.1 only)."
  value       = oci_core_instance.vm[*].private_ip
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

output "token_secret_id" {
  description = "OCID of the Vault secret holding the token (not its value)."
  value       = try(oci_vault_secret.token[0].id, null)
}

output "network_security_group_id" {
  description = "NSG of the instances (no ingress rule, egress 443 only)."
  value       = try(oci_core_network_security_group.vm[0].id, null)
}

output "oke_node_pool_id" {
  description = "OCID of the OKE node pool, when created."
  value       = try(oci_containerengine_node_pool.this[0].id, null)
}

output "helm_release" {
  description = "Namespace, name and status of the piap Helm release, when installed."
  value = try({
    namespace = module.chart[0].namespace
    name      = module.chart[0].release_name
    status    = module.chart[0].status
  }, null)
}
