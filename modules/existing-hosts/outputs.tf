output "computers" {
  description = "Name (as shown in My computers) and address of each machine."
  value       = { for k, h in local.hosts : k => h.host }
}

output "image" {
  description = "Image the machines run."
  value       = try(values(module.files)[0].image, null)
}
