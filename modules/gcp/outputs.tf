output "instance_ids" {
  description = "Compute Engine instance IDs."
  value       = google_compute_instance.vm[*].instance_id
}

output "private_ips" {
  description = "Internal IPs of the VMs (port 9090 is published on 127.0.0.1 only)."
  value       = [for vm in google_compute_instance.vm : vm.network_interface[0].network_ip]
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
  description = "Secret Manager secret holding the token (not its value)."
  value       = try(google_secret_manager_secret.token[0].id, null)
}

output "service_account_email" {
  description = "Service account of the VMs."
  value       = try(google_service_account.vm[0].email, null)
}

output "gke_node_pool_name" {
  description = "Name of the GKE node pool, when created."
  value       = try(google_container_node_pool.this[0].name, null)
}

output "helm_release" {
  description = "Namespace, name and status of the piap Helm release, when installed."
  value = try({
    namespace = module.chart[0].namespace
    name      = module.chart[0].release_name
    status    = module.chart[0].status
  }, null)
}
