# Módulo `oci`

Despliega ordenadores de piap en Oracle Cloud Infrastructure (formas Flex, GPU o Arm) y, opcionalmente, un node pool en un cluster OKE existente con el chart Helm oficial.

## Qué crea

- Secreto en un OCI Vault existente (`vault_id` y `kms_key_id`) con el token.
- Con `create_iam`: dynamic group con las instancias creadas y una política que solo permite `read secret-bundles` de ese secreto.
- NSG con una única regla de salida TCP 443 y ninguna de entrada.
- `instance_count` instancias con la imagen de plataforma Canonical Ubuntu 24.04 más reciente compatible con la forma (o `image_id`), volumen de arranque del tamaño de `root_disk_size_gb` y el cloud-init de `node-cloud-init`. La instancia lee el token con la imagen `ghcr.io/oracle/oci-cli` y su instance principal.
- Con `oke.enabled`: node pool con la imagen de nodo OKE que indiques, etiqueta `piap-node/pool` (y `nvidia.com/gpu.present` con GPU) y el chart oficial.

## Uso

```hcl
module "piap_node" {
  source = "../../modules/oci"

  name           = "gpu-nube"
  region         = "us-ashburn-1"
  tenancy_ocid   = var.tenancy_ocid
  compartment_id = var.compartment_id
  subnet_id      = oci_core_subnet.private.id
  vault_id       = var.vault_id
  kms_key_id     = var.kms_key_id
  piap_token     = var.piap_token
  gpu            = true
  shape          = "VM.GPU.A10.1"
  instance_count = 1
}
```

## Variables propias

| Variable | Por defecto | Qué hace |
| --- | --- | --- |
| `region` | (obligatoria) | Región; debe coincidir con la del proveedor. |
| `tenancy_ocid` / `compartment_id` | (obligatorias) | Tenancy (dynamic group) y compartimento de los recursos. |
| `subnet_id` | (obligatoria) | Subred. Sus security lists también se aplican: déjalas sin reglas de entrada. |
| `availability_domain_numbers` | `[1]` | Dominios de disponibilidad en reparto circular. |
| `shape` / `shape_ocpus` / `shape_memory_gbs` | `VM.Standard.E5.Flex` / `4` / `32` | Forma y tamaño (OCPU y memoria solo en formas Flex). |
| `image_id` | `null` | Imagen propia. |
| `assign_public_ip` | `false` | IP pública (solo salida). |
| `ssh_authorized_keys` | `null` | Llaves SSH opcionales del usuario `ubuntu`. |
| `vault_id` / `kms_key_id` | `null` | Vault y llave maestra para el secreto (obligatorias con máquinas). |
| `create_iam` | `true` | Crea el dynamic group y la política (requiere permisos de IAM en el tenancy). |
| `oci_cli_image` | `ghcr.io/oracle/oci-cli:20261202` | Imagen con la que la máquina lee el secreto. |
| `freeform_tags` | `{}` | Tags adicionales. |
| `oke` | `{}` | Objeto con `enabled`, `cluster_id`, `kubernetes_version`, `image_id`, `shape`, `ocpus`, `memory_gbs`, `node_count`, `boot_volume_size_gb`, `subnet_id`, `install_chart`, `namespace`, `replicas`, `storage_class`, `persistence_size`, `network_policy`, `install_nvidia_device_plugin`, `extra_values`. |

## Notas

- El node pool de OKE no recibe taint: el recurso de OCI no lo admite directamente. Los pods del chart se fijan al pool con el `nodeSelector` `piap-node/pool`.
- `oke.image_id` debe ser una imagen de nodo OKE para la forma (con GPU, una imagen GPU); búscala con `oci ce node-pool-options get --node-pool-option-id all`.
- La política queda limitada a las instancias creadas; si cambias `instance_count`, Terraform actualiza la regla del dynamic group.

## Salidas

`instance_ids`, `private_ips`, `node_names`, `image`, `variant`, `token_secret_id`, `network_security_group_id`, `oke_node_pool_id`, `helm_release`. Ninguna contiene el token.
