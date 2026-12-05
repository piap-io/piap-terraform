locals {
  variant = coalesce(var.variant, var.gpu ? "cuda" : "cpu")
  gpu     = local.variant == "cuda"
  network = lookup(var.node_env, "PIAP_NETWORK", "prod")

  node_names = [for i in range(var.instance_count) : "${var.name}-${i}"]
}

locals {
  vms_enabled = var.instance_count > 0

  tags = merge({
    "app"        = "piap-node"
    "managed-by" = "terraform"
  }, var.tags)

  token_fetch_script = <<-EOT
    docker run --rm --network host ${var.aws_cli_image} \
      secretsmanager get-secret-value \
      --region ${data.aws_region.current.region} \
      --secret-id ${try(aws_secretsmanager_secret.token[0].arn, "")} \
      --query SecretString --output text
  EOT
}
