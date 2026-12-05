locals {
  gke_enabled    = var.gke.enabled
  gke_pool_label = { "piap-node/pool" = var.name }

  gke_dedicated_toleration = [{
    key      = "piap-node/dedicated"
    operator = "Equal"
    value    = "true"
    effect   = "NoSchedule"
  }]
}

# GKE installs the NVIDIA driver and device plugin and adds the nvidia.com/gpu taint on GPU nodes.
resource "google_container_node_pool" "this" {
  count = local.gke_enabled ? 1 : 0

  project    = var.project_id
  name       = "${var.name}-${local.variant}"
  cluster    = var.gke.cluster
  location   = var.gke.location
  node_count = var.gke.node_count

  management {
    auto_repair  = true
    auto_upgrade = true
  }

  node_config {
    machine_type    = var.gke.machine_type
    disk_size_gb    = var.gke.disk_size_gb
    disk_type       = "pd-balanced"
    spot            = var.gke.spot
    oauth_scopes    = ["https://www.googleapis.com/auth/cloud-platform"]
    labels          = merge(local.gke_pool_label, local.gpu ? { "nvidia.com/gpu.present" = "true" } : {})
    resource_labels = local.labels

    dynamic "taint" {
      for_each = var.gke.dedicated ? [1] : []
      content {
        key    = "piap-node/dedicated"
        value  = "true"
        effect = "NO_SCHEDULE"
      }
    }

    dynamic "guest_accelerator" {
      for_each = local.gpu && var.gke.gpu_type != null ? [1] : []
      content {
        type  = var.gke.gpu_type
        count = var.gke.gpu_count

        gpu_driver_installation_config {
          gpu_driver_version = "LATEST"
        }
      }
    }

    shielded_instance_config {
      enable_secure_boot          = true
      enable_integrity_monitoring = true
    }
  }
}

module "chart" {
  source = "../piap-chart"
  count  = local.gke_enabled && var.gke.install_chart ? 1 : 0

  piap_token                   = var.piap_token
  chart_version                = var.image_version == "" ? "0.1.0" : var.image_version
  variant                      = local.variant
  network                      = local.network
  namespace                    = var.gke.namespace
  replicas                     = var.gke.replicas
  storage_class                = var.gke.storage_class
  persistence_size             = var.gke.persistence_size
  network_policy               = var.gke.network_policy
  node_selector                = local.gke_pool_label
  tolerations                  = var.gke.dedicated ? local.gke_dedicated_toleration : []
  install_nvidia_device_plugin = var.gke.install_nvidia_device_plugin
  extra_values                 = var.gke.extra_values

  depends_on = [google_container_node_pool.this]
}
