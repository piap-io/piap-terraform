output "instance_ids" {
  description = "EC2 instance IDs."
  value       = aws_instance.vm[*].id
}

output "private_ips" {
  description = "Private IPs of the instances (port 9090 is published on 127.0.0.1 only)."
  value       = aws_instance.vm[*].private_ip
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

output "token_secret_arn" {
  description = "ARN of the Secrets Manager secret holding the token (not its value)."
  value       = try(aws_secretsmanager_secret.token[0].arn, null)
}

output "security_group_id" {
  description = "Security group of the instances (no inbound rules, egress 443 only)."
  value       = try(aws_security_group.vm[0].id, null)
}

output "eks_node_group_name" {
  description = "Name of the EKS node group, when created."
  value       = try(aws_eks_node_group.this[0].node_group_name, null)
}

output "helm_release" {
  description = "Namespace, name and status of the piap Helm release, when installed."
  value = try({
    namespace = module.chart[0].namespace
    name      = module.chart[0].release_name
    status    = module.chart[0].status
  }, null)
}
