output "namespace" {
  description = "Namespace where piap runs."
  value       = module.piap_node.namespace
}

output "status" {
  description = "Helm release status."
  value       = module.piap_node.status
}
