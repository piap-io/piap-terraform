locals {
  aks_enabled    = var.aks.enabled
  aks_pool_label = { "piap-node/pool" = var.name }

  aks_dedicated_toleration = [{
    key      = "piap-node/dedicated"
    operator = "Equal"
    value    = "true"
    effect   = "NoSchedule"
  }]
}

resource "azurerm_kubernetes_cluster_node_pool" "this" {
  count = local.aks_enabled ? 1 : 0

  name                  = var.aks.node_pool_name
  kubernetes_cluster_id = var.aks.cluster_id
  vm_size               = var.aks.vm_size
  node_count            = var.aks.node_count
  os_disk_size_gb       = var.aks.disk_size_gb
  vnet_subnet_id        = var.aks.subnet_id
  zones                 = var.aks.zones
  priority              = var.aks.spot ? "Spot" : "Regular"
  eviction_policy       = var.aks.spot ? "Delete" : null
  node_labels           = merge(local.aks_pool_label, local.gpu ? { "nvidia.com/gpu.present" = "true" } : {})
  node_taints           = var.aks.dedicated ? ["piap-node/dedicated=true:NoSchedule"] : []
  tags                  = local.tags
}

module "chart" {
  source = "../piap-chart"
  count  = local.aks_enabled && var.aks.install_chart ? 1 : 0

  piap_token                   = var.piap_token
  chart_version                = var.image_version == "" ? "0.1.0" : var.image_version
  variant                      = local.variant
  network                      = local.network
  namespace                    = var.aks.namespace
  replicas                     = var.aks.replicas
  storage_class                = var.aks.storage_class
  persistence_size             = var.aks.persistence_size
  network_policy               = var.aks.network_policy
  node_selector                = local.aks_pool_label
  tolerations                  = var.aks.dedicated ? local.aks_dedicated_toleration : []
  install_nvidia_device_plugin = var.aks.install_nvidia_device_plugin
  extra_values                 = var.aks.extra_values

  depends_on = [azurerm_kubernetes_cluster_node_pool.this]
}
