# piap on machines that already exist (VMs in any cloud or on-premise
# servers), installed over SSH. Nothing is created in a cloud account.
module "piap_node" {
  source = "../../modules/existing-hosts"

  piap_token      = var.piap_token
  hosts           = var.hosts
  ssh_user        = var.ssh_user
  ssh_private_key = var.ssh_private_key_file == null ? null : file(pathexpand(var.ssh_private_key_file))
  gpu             = var.gpu

  node_env = {
    PIAP_MAX_MEMORY_PERCENT = "70"
    PIAP_DISK_GB            = "40"
  }
}
