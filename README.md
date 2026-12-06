# piap-terraform

**Español** | [English](README.en.md) | [Português](README.pt.md)

Módulos de Terraform para desplegar ordenadores de piap (la imagen oficial `registry.piap.io/piap/node`) en cómputo nuevo o en el que ya tienes: máquinas virtuales nuevas en AWS, Google Cloud, Azure y Oracle Cloud, node pools nuevos en tu cluster, un cluster Kubernetes que ya existe (en cualquier nube u on-premise) o máquinas y servidores que ya existen, por SSH.

Cada máquina o pod aparece en tu Cuenta, en Mis ordenadores, como un ordenador con la etiqueta Servidor. La guía de referencia es la documentación pública para developers: https://piap.io/developers

## Qué módulo uso

No hace falta clonar este repositorio: en tu código de Terraform apunta `source` a GitHub con una versión fija (`ref`) y pasa solo las variables. `terraform init` baja el módulo por ti.

| Lo que tienes | Módulo | Qué hace |
| --- | --- | --- |
| Una cuenta de nube y quieres máquinas nuevas | `//modules/aws`, `//modules/gcp`, `//modules/azure` u `//modules/oci` | Crea las máquinas virtuales (con o sin GPU), guarda el token en el gestor de secretos de la nube y deja el nodo corriendo. |
| Un cluster en la nube y quieres nodos nuevos para piap | El mismo módulo de tu nube con `eks`, `gke`, `aks` u `oke` | Crea un node pool en tu cluster e instala el chart oficial en él. |
| Un cluster Kubernetes que ya existe, en cualquier nube u on-premise (EKS, GKE, AKS, OKE, k3s, RKE2, ...) | `//modules/kubernetes` | Instala el chart oficial en los nodos que ya tienes, sin crear nada en la nube. |
| Máquinas virtuales o servidores que ya existen, en cualquier nube u on-premise | `//modules/existing-hosts` | Se conecta por SSH e instala Docker, NVIDIA Container Toolkit si hay GPU y el servicio del nodo. |

Máquinas nuevas en AWS (y, si quieres, un node pool nuevo en tu cluster EKS):

```hcl
variable "piap_token" {
  type      = string
  sensitive = true
}

module "piap_node" {
  source = "github.com/piap-io/piap-terraform//modules/aws?ref=v0.1.0"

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

Para otra nube cambia la ruta: `//modules/gcp`, `//modules/azure` u `//modules/oci` (sus variables están en la tabla de abajo, en el README de cada módulo y en `examples/<nube>/`).

Un cluster Kubernetes que ya existe (configura los proveedores con tu kubeconfig):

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
  }
}
```

Máquinas o servidores que ya existen (root o un usuario con sudo sin contraseña):

```hcl
module "piap_node" {
  source = "github.com/piap-io/piap-terraform//modules/existing-hosts?ref=v0.1.0"

  piap_token      = var.piap_token
  ssh_user        = "ubuntu"
  ssh_private_key = file("~/.ssh/id_ed25519")
  gpu             = false

  hosts = [
    { name = "oficina-1", host = "192.168.1.20" },
    { name = "oficina-2", host = "192.168.1.21", user = "admin", port = 2222 },
  ]
}
```

Y en todos los casos:

```bash
read -rs TF_VAR_piap_token && export TF_VAR_piap_token
terraform init
terraform apply
```

Para actualizar, sube el `ref` a una versión nueva y corre `terraform init -upgrade`. Fija siempre una versión: no uses `main`.

## Qué despliega

| Módulo | Máquinas virtuales | Kubernetes (opcional) |
| --- | --- | --- |
| `modules/aws` | EC2 con Ubuntu 24.04, token en Secrets Manager, rol de instancia que solo puede leer ese secreto, grupo de seguridad sin reglas de entrada y salida solo por 443 | Managed node group en un cluster EKS existente (AMI AL2023 estándar o NVIDIA) y el chart oficial |
| `modules/gcp` | Compute Engine con Ubuntu 24.04, GPU opcional (`guest_accelerator` o familias con GPU incluida), token en Secret Manager, cuenta de servicio propia, firewall que niega toda entrada y toda salida salvo 443 | Node pool en un cluster GKE existente, con instalación de drivers de GKE, y el chart oficial |
| `modules/azure` | VM Linux con Ubuntu 24.04, token en Key Vault, identidad administrada con permiso solo de lectura del secreto, NSG que niega toda entrada y toda salida salvo 443 | Node pool en un cluster AKS existente, device plugin de NVIDIA y el chart oficial |
| `modules/oci` | Instancia de cómputo (Flex, GPU o Arm) con Ubuntu 24.04, token en OCI Vault, dynamic group y política que solo leen ese secreto, NSG con una sola regla de salida por 443 | Node pool en un cluster OKE existente y el chart oficial |
| `modules/kubernetes` | | Cluster que ya existe, en cualquier nube u on-premise: Secrets del token y de descarga, chart oficial y, opcionalmente, el device plugin de NVIDIA. No crea nodos |
| `modules/existing-hosts` | Máquinas o servidores que ya existen, por SSH (Debian, Ubuntu o familia RHEL): Docker, NVIDIA Container Toolkit con GPU y la misma unidad systemd que las máquinas nuevas | |
| `modules/node-cloud-init` | Interno: genera el cloud-init común y los archivos del servicio (Docker, NVIDIA Container Toolkit, unidad systemd) | |
| `modules/piap-chart` | | Interno: Secrets del token y de descarga, chart `oci://registry.piap.io/piap/charts/node` y, opcionalmente, el device plugin de NVIDIA |

En `examples/<nube>/` hay un módulo raíz mínimo por nube que crea además la red de salida (VPC por defecto en AWS, VPC con Cloud NAT en Google Cloud, VNet con NAT gateway en Azure, VCN con NAT gateway en OCI). `examples/kubernetes/` y `examples/existing-hosts/` usan lo que ya tienes.

## Cómo funciona en una máquina virtual

1. Terraform guarda el token en el gestor de secretos de la nube. El token nunca va en el user-data, en las etiquetas ni en los outputs.
2. cloud-init instala Docker desde el repositorio oficial de Docker y, con GPU, el driver de NVIDIA (rama `570-server` por defecto, la documentación pide 531 o posterior) y NVIDIA Container Toolkit, y configura el runtime de Docker con `nvidia-ctk`. Si instaló el driver, reinicia una vez.
3. La unidad `piap-node.service` de systemd, en cada arranque:
   - lee el token del gestor de secretos con la identidad de la máquina y lo deja en `/etc/piap/token` (dueño 65532, modo 0400);
   - entra al registry con `docker login registry.piap.io -u token --password-stdin`;
   - descarga la imagen solo si no está (para no gastar el tope diario de descargas);
   - ejecuta el contenedor con las opciones de la documentación: `--read-only --tmpfs /tmp`, `--stop-timeout 90`, volumen `piap-data` en `/data`, el token como archivo con `PIAP_TOKEN_FILE`, `--gpus all` con la variante `cuda` y el puerto 9090 publicado solo en `127.0.0.1`.
4. systemd reemplaza `--restart unless-stopped`: reinicia el contenedor si falla, salvo con los códigos de salida 2 (configuración inválida) y 3 (token rechazado), que según la documentación no se arreglan reiniciando.

Rotar el token: crea uno nuevo en la Cuenta, actualiza `piap_token` y aplica (Terraform cambia el secreto, no las máquinas), reinicia el servicio en cada máquina (`sudo systemctl restart piap-node`) y revoca el token anterior.

Actualizar la versión en una máquina existente: `sudo piap-node-update 0.2.0-cpu` (o `-cuda`). Descarga el tag nuevo y reinicia el servicio; el apagado ordenado devuelve los pedidos en curso a la red y tu reputación se mantiene intacta. Cambiar `image_version` en Terraform cambia el cloud-init: en AWS y Azure eso reemplaza las máquinas; en las demás nubes puede quedar como un cambio de metadatos sin efecto en una máquina en marcha, así que para máquinas existentes usa `piap-node-update`.

## Requisitos

- Terraform 1.9 o posterior (o Docker, para validar con la imagen oficial).
- Un token para servidores con los alcances `pull` y `computers` (Cuenta, sección Tokens para servidores). Se pasa por variable de entorno, nunca en un archivo del repositorio:

  ```bash
  read -rs TF_VAR_piap_token && export TF_VAR_piap_token
  ```

- Salida por HTTPS (443) hacia `api.piap.io`, `models.piap.io` y `registry.piap.io` (o `staging-*` con `PIAP_NETWORK=lab`). No hace falta ningún puerto de entrada. Los paquetes del sistema se descargan de los espejos HTTPS de Ubuntu, Docker y NVIDIA, así que la máquina tampoco necesita el puerto 80.
- Reloj sincronizado por NTP (cloud-init activa `timedatectl set-ntp true`).
- Disco: el disco de arranque guarda el sistema, Docker y el volumen `/data`; el mínimo aceptado es 80 GB (60 GB o más para `/data`, como pide la documentación). `PIAP_DISK_GB` debe quedar por debajo del espacio de `/data`.

## Uso rápido desde un clon

```bash
cd examples/aws
cp terraform.tfvars.example terraform.tfvars
read -rs TF_VAR_piap_token && export TF_VAR_piap_token
terraform init
terraform apply
```

## Variables comunes de los módulos de nube

| Variable | Por defecto | Qué hace |
| --- | --- | --- |
| `name` | `piap-node` | Prefijo de los recursos; los ordenadores se llaman `<name>-0`, `<name>-1`, ... (`PIAP_NAME`). |
| `piap_token` | (obligatoria, sensible) | Token para servidores `piap_st_...` con `pull` y `computers`. |
| `gpu` | `false` | GPU NVIDIA; elige la variante `cuda`. |
| `variant` | `null` | `cpu` o `cuda`; `null` la deduce de `gpu`. |
| `image_version` | `0.1.0` | Versión fija; el tag es `<version>-<variante>`. Vacío usa el tag flotante (`cpu` o `cuda`). También fija la versión del chart. |
| `node_env` | `{}` | Variables documentadas del contenedor: `PIAP_NETWORK`, `PIAP_MODELS`, `PIAP_MAX_MEMORY_PERCENT`, `PIAP_DISK_GB`, `PIAP_MAX_CONCURRENT`, `PIAP_DAILY_TOKENS`, `PIAP_HOURS`, `PIAP_DAYS`, `TZ`, `PIAP_YIELD`, `PIAP_OWN_USE`, `PIAP_NETWORKS`, `PIAP_LOCATION`, `PIAP_REGION`, `PIAP_GRACE_SECONDS`, `PIAP_LOG_FORMAT`, `PIAP_LOG_LEVEL`, `PIAP_ACCELERATION`, `HTTPS_PROXY`, `NO_PROXY`. El módulo maneja `PIAP_TOKEN_FILE` y `PIAP_NAME`. |
| `instance_count` | `1` | Cantidad de máquinas (un contenedor por máquina). `0` no crea ninguna. |
| `architecture` | `amd64` | `amd64` o `arm64` (las variantes `cpu` y `cuda` existen para las dos). |
| `root_disk_size_gb` | `100` | Disco de arranque (mínimo 80). |
| `install_nvidia_driver` | `true` | Con GPU, instala el driver si la imagen no lo trae. |
| `nvidia_driver_branch` | `570` | Rama del driver de servidor de NVIDIA (531 o posterior). |
| `publish_metrics_port` | `true` | Publica 9090 solo en `127.0.0.1` de la máquina. |

La región se toma de la variable `region` (AWS y OCI), `region`/`zone` (Google Cloud) o `location` (Azure). El tamaño se elige con `instance_type`, `machine_type`, `vm_size` o `shape` según la nube. Cada módulo tiene su README con las variables propias y la parte de Kubernetes.

## Node pools nuevos en tu cluster

Cada módulo de nube puede crear un node pool en un cluster existente (`eks`, `gke`, `aks`, `oke`) e instalar el chart oficial con:

- los Secrets `piap-token` y `piap-registry` creados por Terraform (`token.existingSecret` y `registry.pullSecret.name`), para que el token no quede en los valores del release;
- `kind: StatefulSet`, volumen de `60Gi` en `/data`, NetworkPolicy del chart activada (salida solo por 443 y DNS);
- `nodeSelector` `piap-node/pool=<name>` y, salvo en OKE, el taint `piap-node/dedicated=true:NoSchedule` en el node pool con su toleration;
- con GPU, la variante `cuda`, `gpu.enabled` y la etiqueta `nvidia.com/gpu.present=true` en los nodos.

Los proveedores `helm` y `kubernetes` se configuran en tu módulo raíz (los ejemplos muestran cómo para cada nube). El token queda en el estado de Terraform como en cualquier Secret gestionado con Terraform: guarda el estado en un backend cifrado y con acceso restringido.

## Un cluster que ya existe

`modules/kubernetes` instala piap en los nodos que tu cluster ya tiene. Sirve para EKS, GKE, AKS, OKE, k3s, RKE2 o un cluster propio on-premise.

- Los proveedores `helm` y `kubernetes` los configuras tú (kubeconfig, o los datos del cluster de tu nube) en tu módulo raíz.
- Necesitas una StorageClass para `/data` (`storage_class`; `null` usa la del cluster por defecto). On-premise sirven local-path, Longhorn, Ceph o la que tengas.
- Con GPU NVIDIA (`gpu = true`), los nodos necesitan el driver y el device plugin. Si tu cluster no tiene el device plugin ni el GPU Operator, usa `install_nvidia_device_plugin = true`. Con `node_selector` y `tolerations` eliges en qué nodos corre.
- `node_env` usa los mismos nombres que en Docker; el módulo los pasa a los valores del chart.
- Ver `modules/kubernetes/README.md` para todas las variables.

## Máquinas o servidores que ya existen

`modules/existing-hosts` instala el nodo en máquinas Linux que ya tienes, en cualquier nube u on-premise, conectándose por SSH:

1. Sube el token a un archivo que solo root puede leer (`/etc/piap/token-source`), dentro de una carpeta temporal privada. El token no aparece en el plan, en los outputs ni en los logs.
2. Instala Docker desde el repositorio oficial si no está (Debian, Ubuntu y derivadas, o la familia RHEL: RHEL, Rocky, Alma, Fedora).
3. Con GPU, comprueba que `nvidia-smi` funcione (el driver 531 o posterior debe estar instalado) e instala NVIDIA Container Toolkit.
4. Escribe los mismos archivos que usan las máquinas nuevas (unidad `piap-node.service`, `piap-node-update`, ...), arranca el servicio y espera a que quede corriendo.

Cambiar la versión, `node_env` o el token vuelve a aplicar la instalación en cada máquina. Quitar una máquina de `hosts` detiene y desactiva el nodo en ella; el volumen `piap-data` queda, así que si la vuelves a agregar no descarga los modelos de nuevo. Dale un `name` a cada máquina para que no cambie si reordenas la lista. El usuario SSH debe ser root o tener sudo sin contraseña. Para flotas grandes o si ya usas Ansible, también está [piap-ansible](https://github.com/piap-io/piap-ansible).

## Validación

Sin instalar Terraform, con Docker:

```bash
./scripts/validate.sh
```

Ejecuta `terraform fmt -recursive -check` y, para cada ejemplo (también `kubernetes` y `existing-hosts`), `terraform init -backend=false` y `terraform validate` con la imagen `hashicorp/terraform:latest`.

## Seguridad

- Ninguna regla de entrada en ninguna nube. En Google Cloud y Azure además se niega explícitamente toda entrada y toda salida que no sea 443.
- En máquinas nuevas, el token vive en el gestor de secretos y la identidad de cada máquina solo puede leer ese secreto. En máquinas existentes, queda en un archivo que solo root puede leer. Todas las variables del token son `sensitive` y no hay outputs con su valor.
- El contenedor corre como el usuario 65532, sin root, con sistema de archivos de solo lectura, como indica la documentación.
- IMDSv2 obligatorio en AWS; OS Login y bloqueo de llaves SSH del proyecto en Google Cloud; autenticación por contraseña desactivada en Azure.
- Pon los servidores en una red aparte de tus sistemas internos (los ejemplos crean una red dedicada).

## Pendientes (TODO)

Cosas que la documentación pública no especifica y que este repositorio deja abiertas:

- TODO: las variantes `rocm` (AMD) y `vulkan` (AMD e Intel) existen en la documentación, pero estos módulos solo admiten `cpu` y `cuda`, porque las nubes cubiertas ofrecen GPU NVIDIA. Para AMD o Intel en Kubernetes usa `extra_values` del chart (`image.variant`, `gpu.vendor`, `gpu.supplementalGroups`).
- TODO: la documentación no publica la lista de versiones de la imagen ni del chart más allá de `0.1.0`; revisa la versión vigente antes de fijar `image_version`.
- TODO: la documentación no indica una AMI o imagen de VM oficial de piap; se usa Ubuntu 24.04 LTS de Canonical.
- TODO: la documentación recomienda verificar la firma de la imagen con cosign; estos módulos no lo hacen en la máquina. En Kubernetes puedes aplicar la política de admisión de la guía de Actualizaciones.

## Licencia

Apache-2.0. Ver [LICENSE](LICENSE).
