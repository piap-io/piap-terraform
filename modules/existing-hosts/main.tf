locals {
  variant = coalesce(var.variant, var.gpu ? "cuda" : "cpu")

  hosts = {
    for i, h in var.hosts : coalesce(h.name, "${var.name}-${i}") => {
      host = h.host
      user = coalesce(h.user, var.ssh_user)
      port = coalesce(h.port, 22)
    }
  }

  stage = "/tmp/piap-node-install"
}

# The same service files cloud-init writes on new machines; the token is read
# from a root-only file uploaded by this module instead of a cloud secret manager.
module "files" {
  source   = "../node-cloud-init"
  for_each = local.hosts

  node_name            = each.key
  variant              = local.variant
  image_version        = var.image_version
  node_env             = var.node_env
  publish_metrics_port = var.publish_metrics_port
  token_fetch_script   = "cat /etc/piap/token-source"
}

# One per machine. Removing a machine from hosts stops and disables the node there
# (the data volume piap-data stays, so adding it back does not download models again).
resource "terraform_data" "host" {
  for_each = local.hosts

  input = {
    host                = each.value.host
    user                = each.value.user
    port                = each.value.port
    private_key         = var.ssh_private_key
    bastion_host        = try(var.bastion.host, null)
    bastion_user        = try(coalesce(var.bastion.user, each.value.user), null)
    bastion_port        = try(var.bastion.port, null)
    bastion_private_key = coalesce(var.bastion_private_key, var.ssh_private_key, "-")
  }

  provisioner "remote-exec" {
    when       = destroy
    on_failure = continue

    connection {
      type                = "ssh"
      host                = self.input.host
      user                = self.input.user
      port                = self.input.port
      private_key         = self.input.private_key
      agent               = self.input.private_key == null
      bastion_host        = self.input.bastion_host
      bastion_user        = self.input.bastion_user
      bastion_port        = self.input.bastion_port
      bastion_private_key = self.input.bastion_private_key == "-" ? null : self.input.bastion_private_key
    }

    inline = [
      "S=; [ \"$(id -u)\" = 0 ] || S='sudo -n'",
      "$S systemctl disable --now piap-node.service || true",
      "$S rm -f /etc/systemd/system/piap-node.service /etc/piap/token /etc/piap/token-source /etc/piap/image /etc/piap/node.env /usr/local/sbin/piap-node-*",
      "$S systemctl daemon-reload || true",
    ]
  }
}

# Installs or updates the node. Replaced (and run again) when the configuration,
# the image or the token change; it does not uninstall anything.
resource "terraform_data" "install" {
  for_each = local.hosts

  triggers_replace = {
    host    = each.value.host
    files   = sha256(jsonencode(module.files[each.key].files))
    script  = sha256(local.install_script)
    token   = sha256(var.piap_token)
    machine = terraform_data.host[each.key].id
  }

  connection {
    type                = "ssh"
    host                = each.value.host
    user                = each.value.user
    port                = each.value.port
    private_key         = var.ssh_private_key
    agent               = var.ssh_private_key == null
    bastion_host        = try(var.bastion.host, null)
    bastion_user        = try(coalesce(var.bastion.user, each.value.user), null)
    bastion_port        = try(var.bastion.port, null)
    bastion_private_key = coalesce(var.bastion_private_key, var.ssh_private_key, "-") == "-" ? null : coalesce(var.bastion_private_key, var.ssh_private_key)
  }

  # Private staging directory: the token never sits in a world-readable file.
  provisioner "remote-exec" {
    inline = ["rm -rf ${local.stage} && mkdir -m 0700 ${local.stage} && : > ${local.stage}/token && chmod 0600 ${local.stage}/token"]
  }

  provisioner "file" {
    content     = var.piap_token
    destination = "${local.stage}/token"
  }

  provisioner "file" {
    content     = local.install_script
    destination = "${local.stage}/install.sh"
  }

  provisioner "file" {
    content     = join("", [for f in module.files[each.key].files : "${f.path} ${f.permissions} ${base64encode(f.content)}\n"])
    destination = "${local.stage}/files"
  }

  provisioner "remote-exec" {
    inline = [
      "if [ \"$(id -u)\" = 0 ]; then bash ${local.stage}/install.sh ${local.stage}; else sudo -n bash ${local.stage}/install.sh ${local.stage}; fi",
    ]
  }
}

locals {
  install_script = templatefile("${path.module}/templates/install.sh.tftpl", { gpu = local.variant == "cuda" })
}
