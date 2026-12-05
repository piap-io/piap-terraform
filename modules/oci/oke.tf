locals {
  oke_enabled    = var.oke.enabled
  oke_pool_label = { "piap-node/pool" = var.name }
  oke_flex       = endswith(var.oke.shape, ".Flex")
  oke_labels     = merge(local.oke_pool_label, local.gpu ? { "nvidia.com/gpu.present" = "true" } : {})
}

resource "oci_containerengine_node_pool" "this" {
  count = local.oke_enabled ? 1 : 0

  cluster_id         = var.oke.cluster_id
  compartment_id     = var.compartment_id
  name               = "${var.name}-${local.variant}"
  kubernetes_version = var.oke.kubernetes_version
  node_shape         = var.oke.shape
  freeform_tags      = local.freeform_tags

  dynamic "node_shape_config" {
    for_each = local.oke_flex ? [1] : []
    content {
      ocpus         = var.oke.ocpus
      memory_in_gbs = var.oke.memory_gbs
    }
  }

  node_source_details {
    source_type             = "IMAGE"
    image_id                = var.oke.image_id
    boot_volume_size_in_gbs = var.oke.boot_volume_size_gb
  }

  node_config_details {
    size          = var.oke.node_count
    freeform_tags = local.freeform_tags

    dynamic "placement_configs" {
      for_each = var.availability_domain_numbers
      content {
        availability_domain = data.oci_identity_availability_domains.this.availability_domains[placement_configs.value - 1].name
        subnet_id           = coalesce(var.oke.subnet_id, var.subnet_id)
      }
    }
  }

  dynamic "initial_node_labels" {
    for_each = local.oke_labels
    content {
      key   = initial_node_labels.key
      value = initial_node_labels.value
    }
  }
}

module "chart" {
  source = "../piap-chart"
  count  = local.oke_enabled && var.oke.install_chart ? 1 : 0

  piap_token                   = var.piap_token
  chart_version                = var.image_version == "" ? "0.1.0" : var.image_version
  variant                      = local.variant
  network                      = local.network
  namespace                    = var.oke.namespace
  replicas                     = var.oke.replicas
  storage_class                = var.oke.storage_class
  persistence_size             = var.oke.persistence_size
  network_policy               = var.oke.network_policy
  node_selector                = local.oke_pool_label
  install_nvidia_device_plugin = var.oke.install_nvidia_device_plugin
  extra_values                 = var.oke.extra_values

  depends_on = [oci_containerengine_node_pool.this]
}
