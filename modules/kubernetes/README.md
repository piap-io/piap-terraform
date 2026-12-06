# Módulo `kubernetes`

Instala piap en un cluster Kubernetes que ya existe, en cualquier nube u on-premise (EKS, GKE, AKS, OKE, k3s, RKE2, ...). No crea nodos: los pods corren en los nodos que ya tienes. Por dentro usa `modules/piap-chart` (Secrets del token y de descarga, chart oficial `oci://registry.piap.io/piap/charts/node`).

## Uso

```hcl
provider "kubernetes" {
  config_path = "~/.kube/config"
}

provider "helm" {
  kubernetes = {
    config_path = "~/.kube/config"
  }
}

module "piap_node" {
  source = "github.com/piap-io/piap-terraform//modules/kubernetes?ref=v0.1.0"

  name          = "k8s"
  piap_token    = var.piap_token
  gpu           = true
  replicas      = 2
  storage_class = "gp3"
  node_selector = { "nvidia.com/gpu.present" = "true" }

  node_env = {
    PIAP_MAX_MEMORY_PERCENT = "70"
    PIAP_HOURS              = "20:00-08:00"
    TZ                      = "America/Santiago"
  }
}
```

## Variables

| Variable | Por defecto | Qué hace |
| --- | --- | --- |
| `piap_token` | (obligatoria, sensible) | Token para servidores `piap_st_...` con `pull` y `computers`. Solo queda en Secrets de Kubernetes. |
| `name` | `""` | Prefijo del nombre de cada ordenador (`<name>-<pod>`). Vacío usa el nombre del pod. |
| `namespace` / `create_namespace` | `piap` / `true` | Namespace del release; `false` si ya existe. |
| `gpu` / `variant` | `false` / `null` | GPU NVIDIA (variante `cuda`). `variant` la fija manualmente: `cpu` o `cuda`. |
| `image_version` | `0.1.0` | Versión del chart y de la imagen. |
| `replicas` | `1` | Cantidad de ordenadores (pods). |
| `gpu_count` | `1` | GPUs por pod con `gpu`. |
| `storage_class` / `persistence_size` | `null` / `60Gi` | Volumen de `/data`; `null` usa la StorageClass por defecto del cluster. |
| `node_selector` / `tolerations` | `{}` / `[]` | En qué nodos corre. Con GPU se agrega siempre la toleration `nvidia.com/gpu`. |
| `node_env` | `{}` | Ajustes con los mismos nombres que en Docker (`PIAP_MAX_MEMORY_PERCENT`, `PIAP_DISK_GB`, `PIAP_HOURS`, `PIAP_DAYS`, `TZ`, `PIAP_MODELS`, `PIAP_NETWORKS`, `PIAP_NETWORK`, `HTTPS_PROXY`, ...). Se convierten en los valores del chart; los que no tienen valor propio van a `extraEnv`. |
| `install_nvidia_device_plugin` | `false` | Instala el device plugin de NVIDIA si tu cluster no lo tiene. |
| `network_policy` | `true` | NetworkPolicy del chart: salida solo por 443 y DNS. |
| `service_monitor` | `false` | ServiceMonitor (requiere los CRD de Prometheus Operator). |
| `extra_values` | `[]` | Más valores del chart en YAML, aplicados al final. |
| `wait` / `timeout` | `true` / `900` | Esperar a que los pods queden listos. |
