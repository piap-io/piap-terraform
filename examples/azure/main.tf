provider "azurerm" {
  subscription_id = var.subscription_id

  features {
    key_vault {
      purge_soft_delete_on_destroy = true
    }
  }
}

data "azurerm_kubernetes_cluster" "this" {
  count               = var.aks_cluster_name == null ? 0 : 1
  name                = var.aks_cluster_name
  resource_group_name = var.aks_resource_group_name
}

locals {
  kube = try(data.azurerm_kubernetes_cluster.this[0].kube_config[0], null)
}

provider "kubernetes" {
  host                   = try(local.kube.host, null)
  client_certificate     = try(base64decode(local.kube.client_certificate), null)
  client_key             = try(base64decode(local.kube.client_key), null)
  cluster_ca_certificate = try(base64decode(local.kube.cluster_ca_certificate), null)
}

provider "helm" {
  kubernetes = {
    host                   = try(local.kube.host, null)
    client_certificate     = try(base64decode(local.kube.client_certificate), null)
    client_key             = try(base64decode(local.kube.client_key), null)
    cluster_ca_certificate = try(base64decode(local.kube.cluster_ca_certificate), null)
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-piap-node"
  location = var.location
}

# Dedicated network with a NAT gateway: the VMs have no public IP and only egress.
resource "azurerm_virtual_network" "this" {
  name                = "vnet-piap-node"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  address_space       = ["10.42.0.0/24"]
}

resource "azurerm_subnet" "this" {
  name                            = "snet-piap-node"
  resource_group_name             = azurerm_resource_group.this.name
  virtual_network_name            = azurerm_virtual_network.this.name
  address_prefixes                = ["10.42.0.0/26"]
  default_outbound_access_enabled = false
}

resource "azurerm_public_ip" "nat" {
  name                = "pip-piap-node-nat"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  allocation_method   = "Static"
  sku                 = "Standard"
}

resource "azurerm_nat_gateway" "this" {
  name                = "ng-piap-node"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  sku_name            = "Standard"
}

resource "azurerm_nat_gateway_public_ip_association" "this" {
  nat_gateway_id       = azurerm_nat_gateway.this.id
  public_ip_address_id = azurerm_public_ip.nat.id
}

resource "azurerm_subnet_nat_gateway_association" "this" {
  subnet_id      = azurerm_subnet.this.id
  nat_gateway_id = azurerm_nat_gateway.this.id
}

module "piap_node" {
  source = "../../modules/azure"

  name                 = "piap-node"
  resource_group_name  = azurerm_resource_group.this.name
  location             = azurerm_resource_group.this.location
  piap_token           = var.piap_token
  gpu                  = var.gpu
  vm_size              = var.vm_size
  instance_count       = var.instance_count
  subnet_id            = azurerm_subnet.this.id
  admin_ssh_public_key = var.admin_ssh_public_key

  node_env = {
    PIAP_MAX_MEMORY_PERCENT = "70"
    PIAP_DISK_GB            = "40"
  }

  aks = {
    enabled    = var.aks_cluster_name != null
    cluster_id = try(data.azurerm_kubernetes_cluster.this[0].id, null)
    vm_size    = var.gpu ? "Standard_NC8as_T4_v3" : "Standard_D8s_v5"
  }

  depends_on = [azurerm_subnet_nat_gateway_association.this, azurerm_nat_gateway_public_ip_association.this]
}
