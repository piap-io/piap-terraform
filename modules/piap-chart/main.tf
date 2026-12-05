locals {
  gpu = var.variant == "cuda"

  gpu_toleration = { key = "nvidia.com/gpu", operator = "Exists", value = null, effect = "NoSchedule" }

  tolerations = [
    for t in(local.gpu ? concat(var.tolerations, [local.gpu_toleration]) : var.tolerations) :
    { for k, v in t : k => v if v != null }
  ]

  namespace = var.create_namespace ? kubernetes_namespace_v1.this[0].metadata[0].name : var.namespace

  registry = "registry.piap.io"

  values = {
    image = {
      variant = var.variant
    }
    kind     = "StatefulSet"
    replicas = var.replicas
    network  = var.network
    token = {
      existingSecret = kubernetes_secret_v1.token.metadata[0].name
      key            = "token"
    }
    registry = {
      pullSecret = {
        create = false
        name   = kubernetes_secret_v1.registry.metadata[0].name
      }
    }
    persistence = merge(
      { enabled = true, size = var.persistence_size },
      var.storage_class == null ? {} : { storageClass = var.storage_class }
    )
    gpu = {
      enabled = local.gpu
      vendor  = "nvidia"
      count   = var.gpu_count
    }
    nodeSelector = var.node_selector
    tolerations  = local.tolerations
    networkPolicy = {
      enabled = var.network_policy
    }
    metrics = {
      serviceMonitor = {
        enabled = var.service_monitor
      }
    }
  }
}

resource "kubernetes_namespace_v1" "this" {
  count = var.create_namespace ? 1 : 0

  metadata {
    name = var.namespace
    labels = {
      "app.kubernetes.io/managed-by"       = "terraform"
      "pod-security.kubernetes.io/enforce" = "restricted"
    }
  }
}

resource "kubernetes_secret_v1" "token" {
  metadata {
    name      = "piap-token"
    namespace = local.namespace
  }

  type = "Opaque"
  data = {
    token = var.piap_token
  }
}

resource "kubernetes_secret_v1" "registry" {
  metadata {
    name      = "piap-registry"
    namespace = local.namespace
  }

  type = "kubernetes.io/dockerconfigjson"
  data = {
    ".dockerconfigjson" = jsonencode({
      auths = {
        (local.registry) = {
          username = "token"
          password = var.piap_token
          auth     = base64encode("token:${var.piap_token}")
        }
      }
    })
  }
}

resource "helm_release" "nvidia_device_plugin" {
  count = local.gpu && var.install_nvidia_device_plugin ? 1 : 0

  name             = "nvdp"
  repository       = "https://nvidia.github.io/k8s-device-plugin"
  chart            = "nvidia-device-plugin"
  version          = var.nvidia_device_plugin_version
  namespace        = "nvidia-device-plugin"
  create_namespace = true

  values = [yamlencode({
    tolerations = concat(
      [{ key = "CriticalAddonsOnly", operator = "Exists" }],
      local.tolerations
    )
  })]
}

resource "helm_release" "node" {
  name                = var.release_name
  namespace           = local.namespace
  repository          = "oci://${local.registry}/piap/charts"
  chart               = "node"
  version             = var.chart_version
  repository_username = "token"
  repository_password = var.piap_token

  values  = concat([yamlencode(local.values)], var.extra_values)
  wait    = var.wait
  timeout = var.timeout

  depends_on = [helm_release.nvidia_device_plugin]
}
