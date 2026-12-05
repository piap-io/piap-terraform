locals {
  variant = coalesce(var.variant, var.gpu ? "cuda" : "cpu")
  gpu     = local.variant == "cuda"
  network = lookup(var.node_env, "PIAP_NETWORK", "prod")

  node_names = [for i in range(var.instance_count) : "${var.name}-${i}"]
}

locals {
  vms_enabled = var.instance_count > 0

  labels = merge({
    "app"        = "piap-node"
    "managed-by" = "terraform"
  }, var.labels)

  network_tag = "${var.name}-node"

  token_fetch_script = <<-EOT
    python3 - <<'PY'
    import base64, json, urllib.request
    md = urllib.request.Request(
        "http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/token",
        headers={"Metadata-Flavor": "Google"})
    access = json.load(urllib.request.urlopen(md, timeout=10))["access_token"]
    req = urllib.request.Request(
        "https://secretmanager.googleapis.com/v1/${try(google_secret_manager_secret.token[0].name, "")}/versions/latest:access",
        headers={"Authorization": "Bearer " + access})
    data = json.load(urllib.request.urlopen(req, timeout=10))["payload"]["data"]
    print(base64.b64decode(data).decode(), end="")
    PY
  EOT
}
