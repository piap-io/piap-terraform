locals {
  gpu       = var.variant == "cuda"
  image_tag = var.image_version == "" ? var.variant : "${var.image_version}-${var.variant}"
  image     = "${var.image_repository}:${local.image_tag}"

  env = merge(var.node_env, {
    PIAP_NAME       = var.node_name
    PIAP_TOKEN_FILE = "/run/secrets/piap_token"
  })

  env_file = join("\n", [for k in sort(keys(local.env)) : "${k}=${local.env[k]}"])

  # Files of the node service, shared by cloud-init (new machines) and by
  # modules/existing-hosts (machines reached over SSH). None contains a secret.
  files = [
    { path = "/etc/piap/image", permissions = "0644", content = "${local.image}\n" },
    { path = "/etc/piap/node.env", permissions = "0644", content = "${local.env_file}\n" },
    { path = "/usr/local/sbin/piap-node-fetch-token", permissions = "0700", content = "#!/bin/bash\nset -euo pipefail\n${trimspace(var.token_fetch_script)}\n" },
    { path = "/usr/local/sbin/piap-node-prepare", permissions = "0700", content = templatefile("${path.module}/templates/files/piap-node-prepare.sh.tftpl", { gpu = local.gpu }) },
    { path = "/usr/local/sbin/piap-node-run", permissions = "0700", content = templatefile("${path.module}/templates/files/piap-node-run.sh.tftpl", { gpu = local.gpu, publish_metrics_port = var.publish_metrics_port }) },
    { path = "/usr/local/sbin/piap-node-update", permissions = "0700", content = templatefile("${path.module}/templates/files/piap-node-update.sh.tftpl", { image_repository = var.image_repository }) },
    { path = "/etc/systemd/system/piap-node.service", permissions = "0644", content = templatefile("${path.module}/templates/files/piap-node.service.tftpl", {}) },
  ]

  rendered = templatefile("${path.module}/templates/cloud-init.yaml.tftpl", {
    files                 = local.files
    gpu                   = local.gpu
    install_nvidia_driver = var.install_nvidia_driver
    nvidia_driver_branch  = var.nvidia_driver_branch
  })
}
