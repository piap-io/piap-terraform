output "namespace" {
  description = "Namespace of the release."
  value       = helm_release.node.namespace
}

output "release_name" {
  description = "Helm release name."
  value       = helm_release.node.name
}

output "chart_version" {
  description = "Installed chart version."
  value       = helm_release.node.version
}

output "status" {
  description = "Helm release status."
  value       = helm_release.node.status
}
