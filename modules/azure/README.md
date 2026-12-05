# Módulo `azure`

Despliega ordenadores de piap en máquinas virtuales Linux de Azure y, opcionalmente, un node pool en un cluster AKS existente con el chart Helm oficial.

## Qué crea

- Key Vault (modelo de access policies, borrado suave de 7 días, sin protección de purga) con el secreto `piap-token`. Quien ejecuta Terraform recibe permisos sobre los secretos; cada VM recibe solo `Get`.
- NSG asociado a cada NIC: niega toda entrada (incluida la de la VNet), permite salida TCP 443 hacia `Internet` y niega el resto de la salida. El DNS de Azure y el servicio de metadatos no pasan por el NSG.
- `instance_count` VMs `azurerm_linux_virtual_machine` con Ubuntu 24.04 LTS de Canonical (`server` o `server-arm64`), disco Premium SSD, identidad administrada asignada por el sistema, autenticación por contraseña desactivada y el cloud-init de `node-cloud-init`. La VM lee el token con IMDS y la API REST de Key Vault.
- IP pública Standard opcional por VM (solo salida).
- Con `aks.enabled`: node pool (Regular o Spot), etiqueta `piap-node/pool`, taint `piap-node/dedicated`, el device plugin de NVIDIA si hay GPU y el chart oficial.

## Uso

```hcl
module "piap_node" {
  source = "../../modules/azure"

  name                 = "gpu-nube"
  resource_group_name  = "rg-piap"
  location             = "eastus2"
  piap_token           = var.piap_token
  gpu                  = true
  vm_size              = "Standard_NC4as_T4_v3"
  instance_count       = 1
  subnet_id            = azurerm_subnet.piap.id
  admin_ssh_public_key = file("~/.ssh/id_ed25519.pub")

  aks = {
    enabled    = true
    cluster_id = data.azurerm_kubernetes_cluster.this.id
    vm_size    = "Standard_NC8as_T4_v3"
  }
}
```

## Variables propias

| Variable | Por defecto | Qué hace |
| --- | --- | --- |
| `resource_group_name` / `location` | (obligatorias) | Grupo de recursos existente y región. |
| `vm_size` | `Standard_D4s_v5` | Tamaño. Con GPU, serie N con NVIDIA (NC, NVadsA10). Con `arm64`, Dpsv5/Epsv5. |
| `zones` | `[]` | Zonas en reparto circular. |
| `subnet_id` | (obligatoria) | Subred con salida (NAT gateway, firewall o proxy). Las VNets nuevas ya no tienen salida por defecto. |
| `assign_public_ip` | `false` | IP pública por VM (solo salida). |
| `admin_username` / `admin_ssh_public_key` | `piapadmin` / (obligatoria) | Usuario administrador; Azure exige una llave. |
| `key_vault_name` | `null` | Nombre del Key Vault; `null` genera uno único. |
| `tags` | `{}` | Tags adicionales. |
| `aks` | `{}` | Objeto con `enabled`, `cluster_id`, `node_pool_name`, `vm_size`, `node_count`, `disk_size_gb`, `subnet_id`, `zones`, `spot`, `dedicated`, `install_chart`, `namespace`, `replicas`, `storage_class`, `persistence_size`, `network_policy`, `install_nvidia_device_plugin`, `extra_values`. |

## Notas

- La documentación también menciona la extensión de drivers de GPU de NVIDIA para VMs; este módulo instala el driver con `ubuntu-drivers` desde cloud-init. Si prefieres la extensión, pon `install_nvidia_driver = false` y agrégala aparte.
- Si tu política exige Key Vault con RBAC o acceso privado, crea el vault aparte y adapta el módulo; el patrón de lectura por identidad administrada es el mismo.

## Salidas

`vm_ids`, `private_ips`, `node_names`, `image`, `variant`, `key_vault_id`, `network_security_group_id`, `aks_node_pool_id`, `helm_release`. Ninguna contiene el token.
