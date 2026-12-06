output "namespace" {
  description = "Namespace of the release."
  value       = module.chart.namespace
}

output "release_name" {
  description = "Helm release name."
  value       = module.chart.release_name
}

output "chart_version" {
  description = "Installed chart version (same as the image)."
  value       = module.chart.chart_version
}

output "status" {
  description = "Helm release status."
  value       = module.chart.status
}
