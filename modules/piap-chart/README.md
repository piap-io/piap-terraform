# Módulo `piap-chart`

Módulo interno que instala el chart Helm oficial `oci://registry.piap.io/piap/charts/node` en un cluster existente. Lo usan los módulos de nube cuando activas su parte de Kubernetes, y también se puede usar solo con cualquier cluster.

## Qué crea

- Namespace (por defecto `piap`) con el nivel `restricted` de Pod Security, si `create_namespace` es `true`.
- Secret `piap-token` (clave `token`) y Secret de descarga `piap-registry` (`kubernetes.io/dockerconfigjson`, usuario `token`) con el mismo token, como en la guía de Kubernetes.
- Release del chart con `token.existingSecret` y `registry.pullSecret.name`, para que el token no quede en los valores del release.
- Con `variant = "cuda"` e `install_nvidia_device_plugin`: el chart `nvidia-device-plugin` de NVIDIA en el namespace `nvidia-device-plugin`, con las mismas tolerations.

## Uso

```hcl
module "piap_chart" {
  source = "../../modules/piap-chart"

  piap_token    = var.piap_token
  chart_version = "0.1.0"
  variant       = "cuda"
  replicas      = 2
  node_selector = { "nvidia.com/gpu.present" = "true" }

  extra_values = [yamlencode({
    policy = {
      maxMemoryPercent = 70
      diskGB           = 40
      hours            = "20:00-08:00"
      days             = "1-5"
      timezone         = "UTC"
    }
  })]
}
```

## Valores que fija el módulo

`image.variant`, `kind: StatefulSet`, `replicas`, `network`, `token.existingSecret`, `token.key`, `registry.pullSecret.create: false`, `registry.pullSecret.name`, `persistence.enabled`, `persistence.size`, `persistence.storageClass`, `gpu.enabled`, `gpu.vendor: nvidia`, `gpu.count`, `nodeSelector`, `tolerations` (con `nvidia.com/gpu` cuando hay GPU), `networkPolicy.enabled`, `metrics.serviceMonitor.enabled`. El resto de los valores documentados (`policy.*`, `name`, `graceSeconds`, `removeOnExit`, `resources`, `extraEnv`, ...) se pasan con `extra_values`.

## Salidas

`namespace`, `release_name`, `chart_version`, `status`.
