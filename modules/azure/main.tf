data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  upper   = false
  special = false
}

# Token in Key Vault; each VM reads it with its system-assigned identity at every start.
resource "azurerm_key_vault" "this" {
  count = local.vms_enabled ? 1 : 0

  name                       = local.key_vault_name
  location                   = var.location
  resource_group_name        = var.resource_group_name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  rbac_authorization_enabled = false
  purge_protection_enabled   = false
  soft_delete_retention_days = 7
  tags                       = local.tags
}

resource "azurerm_key_vault_access_policy" "deployer" {
  count = local.vms_enabled ? 1 : 0

  key_vault_id       = azurerm_key_vault.this[0].id
  tenant_id          = data.azurerm_client_config.current.tenant_id
  object_id          = data.azurerm_client_config.current.object_id
  secret_permissions = ["Get", "List", "Set", "Delete", "Recover", "Purge"]
}

resource "azurerm_key_vault_secret" "token" {
  count = local.vms_enabled ? 1 : 0

  name         = "piap-token"
  value        = var.piap_token
  key_vault_id = azurerm_key_vault.this[0].id
  content_type = "piap server token"
  tags         = local.tags

  depends_on = [azurerm_key_vault_access_policy.deployer]
}

resource "azurerm_key_vault_access_policy" "vm" {
  count = var.instance_count

  key_vault_id       = azurerm_key_vault.this[0].id
  tenant_id          = data.azurerm_client_config.current.tenant_id
  object_id          = azurerm_linux_virtual_machine.vm[count.index].identity[0].principal_id
  secret_permissions = ["Get"]
}

# No inbound at all (also blocks the VNet); outbound HTTPS only.
resource "azurerm_network_security_group" "vm" {
  count = local.vms_enabled ? 1 : 0

  name                = "${var.name}-nsg"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = local.tags

  security_rule {
    name                       = "deny-all-inbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "allow-https-outbound"
    priority                   = 100
    direction                  = "Outbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "*"
    destination_address_prefix = "Internet"
  }

  security_rule {
    name                       = "deny-all-outbound"
    priority                   = 4096
    direction                  = "Outbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

resource "azurerm_public_ip" "vm" {
  count = var.assign_public_ip ? var.instance_count : 0

  name                = "${local.node_names[count.index]}-pip"
  location            = var.location
  resource_group_name = var.resource_group_name
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = length(var.zones) > 0 ? [var.zones[count.index % length(var.zones)]] : null
  tags                = local.tags
}

resource "azurerm_network_interface" "vm" {
  count = var.instance_count

  name                = "${local.node_names[count.index]}-nic"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = local.tags

  ip_configuration {
    name                          = "primary"
    subnet_id                     = var.subnet_id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = var.assign_public_ip ? azurerm_public_ip.vm[count.index].id : null
  }
}

resource "azurerm_network_interface_security_group_association" "vm" {
  count = var.instance_count

  network_interface_id      = azurerm_network_interface.vm[count.index].id
  network_security_group_id = azurerm_network_security_group.vm[0].id
}

module "cloud_init" {
  source = "../node-cloud-init"
  count  = var.instance_count

  node_name             = local.node_names[count.index]
  variant               = local.variant
  image_version         = var.image_version
  node_env              = var.node_env
  token_fetch_script    = local.token_fetch_script
  install_nvidia_driver = var.install_nvidia_driver
  nvidia_driver_branch  = var.nvidia_driver_branch
  publish_metrics_port  = var.publish_metrics_port
}

resource "azurerm_linux_virtual_machine" "vm" {
  count = var.instance_count

  name                            = local.node_names[count.index]
  location                        = var.location
  resource_group_name             = var.resource_group_name
  size                            = var.vm_size
  zone                            = length(var.zones) > 0 ? var.zones[count.index % length(var.zones)] : null
  admin_username                  = var.admin_username
  disable_password_authentication = true
  network_interface_ids           = [azurerm_network_interface.vm[count.index].id]
  custom_data                     = module.cloud_init[count.index].user_data_base64
  tags                            = merge(local.tags, { variant = local.variant })

  admin_ssh_key {
    username   = var.admin_username
    public_key = var.admin_ssh_public_key
  }

  os_disk {
    name                 = "${local.node_names[count.index]}-osdisk"
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
    disk_size_gb         = var.root_disk_size_gb
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = var.architecture == "arm64" ? "server-arm64" : "server"
    version   = "latest"
  }

  identity {
    type = "SystemAssigned"
  }

  depends_on = [azurerm_key_vault_secret.token, azurerm_network_interface_security_group_association.vm]
}
