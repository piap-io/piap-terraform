locals {
  variant = coalesce(var.variant, var.gpu ? "cuda" : "cpu")
  gpu     = local.variant == "cuda"
  network = lookup(var.node_env, "PIAP_NETWORK", "prod")

  node_names = [for i in range(var.instance_count) : "${var.name}-${i}"]
}

locals {
  vms_enabled = var.instance_count > 0
  flex        = endswith(var.shape, ".Flex")

  freeform_tags = merge({
    "app"        = "piap-node"
    "managed-by" = "terraform"
  }, var.freeform_tags)

  token_fetch_script = <<-EOT
    docker run --rm --network host ${var.oci_cli_image} \
      secrets secret-bundle get \
      --auth instance_principal \
      --region ${var.region} \
      --secret-id ${try(oci_vault_secret.token[0].id, "")} \
      --query 'data."secret-bundle-content".content' --raw-output \
      | base64 -d
  EOT
}
