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

  key_vault_name = coalesce(var.key_vault_name, "kv${substr(replace(var.name, "-", ""), 0, 14)}${random_string.suffix.result}")

  token_fetch_script = <<-EOT
    python3 - <<'PY'
    import json, urllib.request
    md = urllib.request.Request(
        "http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https%3A%2F%2Fvault.azure.net",
        headers={"Metadata": "true"})
    access = json.load(urllib.request.urlopen(md, timeout=10))["access_token"]
    req = urllib.request.Request(
        "${try(azurerm_key_vault.this[0].vault_uri, "")}secrets/piap-token?api-version=7.4",
        headers={"Authorization": "Bearer " + access})
    print(json.load(urllib.request.urlopen(req, timeout=10))["value"], end="")
    PY
  EOT
}
