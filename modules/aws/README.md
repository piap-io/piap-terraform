# Módulo `aws`

Despliega ordenadores de piap en EC2 y, opcionalmente, un managed node group en un cluster EKS existente con el chart Helm oficial.

## Qué crea

- Secreto de Secrets Manager con el token (`recovery_window_in_days` configurable).
- Rol IAM y perfil de instancia con un único permiso: `secretsmanager:GetSecretValue` sobre ese secreto.
- Grupo de seguridad sin reglas de entrada y con salida TCP 443 (IPv4 e IPv6).
- `instance_count` instancias con Ubuntu 24.04 LTS de Canonical (AMI desde el parámetro público de SSM, `amd64` o `arm64`), IMDSv2 obligatorio, disco gp3 cifrado y el cloud-init de `node-cloud-init`. En la máquina, el token se lee con la imagen `public.ecr.aws/aws-cli/aws-cli` y el rol de la instancia.
- Con `eks.enabled`: rol de nodos, managed node group (`AL2023_x86_64_STANDARD`, `AL2023_ARM_64_STANDARD`, `AL2023_x86_64_NVIDIA` o `AL2023_ARM_64_NVIDIA` según variante y arquitectura), etiqueta `piap-node/pool`, taint `piap-node/dedicated` y el chart oficial con el device plugin de NVIDIA si hay GPU.

## Uso

```hcl
module "piap_node" {
  source = "../../modules/aws"

  region         = "us-east-1"
  name           = "gpu-nube"
  piap_token     = var.piap_token
  gpu            = true
  instance_type  = "g5.xlarge"
  instance_count = 2
  subnet_ids     = ["subnet-0123456789abcdef0", "subnet-0fedcba9876543210"]

  node_env = {
    PIAP_MAX_MEMORY_PERCENT = "70"
    PIAP_DISK_GB            = "40"
  }

  eks = {
    enabled        = true
    cluster_name   = "mi-cluster"
    instance_types = ["g5.2xlarge"]
    node_count     = 2
    replicas       = 2
    storage_class  = "gp3"
  }
}
```

## Variables propias

| Variable | Por defecto | Qué hace |
| --- | --- | --- |
| `region` | `null` | Región de todos los recursos regionales; `null` usa la del proveedor. |
| `instance_type` | `m6i.xlarge` | Tipo de instancia. Con GPU: `g4dn`, `g5`, `g6`, ... Con `arm64`: Graviton. |
| `subnet_ids` | (obligatoria) | Subredes, en reparto circular. Las privadas necesitan NAT o proxy de salida. |
| `associate_public_ip` | `false` | IP pública (solo salida; no hay reglas de entrada). |
| `ami_id` | `null` | AMI propia, por ejemplo una con el driver de NVIDIA ya instalado (con `install_nvidia_driver = false`). |
| `key_name` | `null` | Par de llaves opcional. Para entrar a la máquina usa SSM Session Manager u otra vía propia. |
| `secret_recovery_window_days` | `7` | Ventana de recuperación del secreto. |
| `aws_cli_image` | `public.ecr.aws/aws-cli/aws-cli:2.43.3` | Imagen con la que la máquina lee el secreto. |
| `tags` | `{}` | Tags adicionales. |
| `eks` | `{}` | Objeto con `enabled`, `cluster_name`, `subnet_ids`, `instance_types`, `capacity_type` (`ON_DEMAND` o `SPOT`), `node_count`, `disk_size_gb`, `dedicated`, `install_chart`, `namespace`, `replicas`, `storage_class`, `persistence_size`, `network_policy`, `install_nvidia_device_plugin`, `extra_values`. |

Las variables comunes (`name`, `piap_token`, `gpu`, `variant`, `image_version`, `node_env`, `instance_count`, `architecture`, `root_disk_size_gb`, `install_nvidia_driver`, `nvidia_driver_branch`, `publish_metrics_port`) están descritas en el README principal.

## Notas

- La documentación recomienda volúmenes EBS gp3 en EKS: el cluster necesita el driver EBS CSI y una StorageClass gp3 (`eks.storage_class`).
- La AMI acelerada de EKS trae el driver de NVIDIA pero no el device plugin; por eso `eks.install_nvidia_device_plugin` es `true` por defecto. Desactívalo si ya usas el GPU Operator.
- Con nodos spot (`capacity_type = "SPOT"`) la documentación sugiere Deployment con `PIAP_REMOVE_ON_EXIT=true`; puedes pasarlo con `extra_values` (`kind: Deployment`).

## Salidas

`instance_ids`, `private_ips`, `node_names`, `image`, `variant`, `token_secret_arn`, `security_group_id`, `eks_node_group_name`, `helm_release`. Ninguna contiene el token.
