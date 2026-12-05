# Módulo `gcp`

Despliega ordenadores de piap en Compute Engine y, opcionalmente, un node pool en un cluster GKE existente con el chart Helm oficial.

## Qué crea

- Secreto de Secret Manager con el token (replicado solo en `region`) y una versión con su valor.
- Cuenta de servicio de las VMs con `roles/secretmanager.secretAccessor` solo sobre ese secreto.
- Reglas de firewall para la etiqueta de red `<name>-node`: niega toda entrada (prioridad 1000, por encima de las reglas `default-allow-*`), permite salida TCP 443 y niega el resto de la salida. El servidor de metadatos (DNS, NTP, credenciales) siempre es accesible.
- `instance_count` VMs con Ubuntu 24.04 LTS (`ubuntu-2404-lts-amd64` o `-arm64`), disco `pd-balanced`, OS Login, bloqueo de llaves SSH del proyecto y el cloud-init de `node-cloud-init`. La VM lee el token con la API REST de Secret Manager y el token de su cuenta de servicio.
- Con GPU: `guest_accelerator` si defines `gpu_type` (por ejemplo `nvidia-tesla-t4` con `n1-standard-8`), o una familia con GPU incluida (`g2`, `a2`, `a3`) sin `gpu_type`. El mantenimiento del host pasa a `TERMINATE`, como exige Compute Engine para GPU.
- Con `gke.enabled`: node pool con `gpu_driver_installation_config` (GKE instala el driver y el device plugin y pone el taint `nvidia.com/gpu`), etiqueta `piap-node/pool`, taint `piap-node/dedicated` y el chart oficial.

## Uso

```hcl
module "piap_node" {
  source = "../../modules/gcp"

  project_id     = "mi-proyecto"
  region         = "us-central1"
  zone           = "us-central1-a"
  name           = "gpu-nube"
  piap_token     = var.piap_token
  gpu            = true
  machine_type   = "g2-standard-8"
  instance_count = 1
  network        = "projects/mi-proyecto/global/networks/piap"
  subnetwork     = "projects/mi-proyecto/regions/us-central1/subnetworks/piap"

  gke = {
    enabled      = true
    cluster      = "mi-cluster"
    location     = "us-central1"
    machine_type = "g2-standard-8"
    gpu_type     = "nvidia-l4"
  }
}
```

## Variables propias

| Variable | Por defecto | Qué hace |
| --- | --- | --- |
| `project_id` | (obligatoria) | Proyecto. |
| `region` | (obligatoria) | Región del secreto y de la subred. |
| `zone` | (obligatoria) | Zona de las VMs (con GPU, una zona donde exista el tipo de GPU). |
| `machine_type` | `n2-standard-4` | Tipo de máquina. |
| `gpu_type` / `gpu_count` | `null` / `1` | Acelerador a adjuntar. |
| `network` / `subnetwork` | (obligatorias) | Red de las reglas de firewall y subred de las VMs. Sin IP pública necesitan Cloud NAT o proxy de salida. |
| `assign_public_ip` | `false` | IP pública efímera (solo salida). |
| `labels` | `{}` | Etiquetas adicionales. |
| `gke` | `{}` | Objeto con `enabled`, `cluster`, `location`, `machine_type`, `gpu_type`, `gpu_count`, `node_count`, `disk_size_gb`, `spot`, `dedicated`, `install_chart`, `namespace`, `replicas`, `storage_class`, `persistence_size`, `network_policy`, `install_nvidia_device_plugin` (por defecto `false`, GKE lo instala), `extra_values`. |

## Notas

- Con GPU el arranque seguro se desactiva en la VM para no depender de la firma del módulo del driver instalado por `ubuntu-drivers`.
- Las reglas de firewall usan la etiqueta de red; no afectan a otras VMs de la red.

## Salidas

`instance_ids`, `private_ips`, `node_names`, `image`, `variant`, `token_secret_id`, `service_account_email`, `gke_node_pool_name`, `helm_release`. Ninguna contiene el token.
