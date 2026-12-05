locals {
  gpu       = var.variant == "cuda"
  image_tag = var.image_version == "" ? var.variant : "${var.image_version}-${var.variant}"
  image     = "${var.image_repository}:${local.image_tag}"

  env = merge(var.node_env, {
    PIAP_NAME       = var.node_name
    PIAP_TOKEN_FILE = "/run/secrets/piap_token"
  })

  env_file = join("\n", [for k in sort(keys(local.env)) : "${k}=${local.env[k]}"])

  rendered = templatefile("${path.module}/templates/cloud-init.yaml.tftpl", {
    image                 = local.image
    image_repository      = var.image_repository
    env_file              = local.env_file
    token_fetch_script    = trimspace(var.token_fetch_script)
    gpu                   = local.gpu
    install_nvidia_driver = var.install_nvidia_driver
    nvidia_driver_branch  = var.nvidia_driver_branch
    publish_metrics_port  = var.publish_metrics_port
  })
}
