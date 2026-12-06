# Módulo `existing-hosts`

Instala piap en máquinas Linux que ya existen, en cualquier nube u on-premise, conectándose por SSH. No crea nada en una cuenta de nube.

Sistemas: Debian, Ubuntu y derivadas, y la familia RHEL (RHEL, Rocky, Alma, Fedora). El usuario SSH debe ser root o tener sudo sin contraseña, y la máquina necesita `scp` (paquete `openssh-client` u `openssh-clients`, presente en casi todas las instalaciones). Con GPU NVIDIA, el driver 531 o posterior debe estar instalado; el módulo instala NVIDIA Container Toolkit.

## Uso

```hcl
module "piap_node" {
  source = "github.com/piap-io/piap-terraform//modules/existing-hosts?ref=v0.1.0"

  piap_token      = var.piap_token
  ssh_user        = "ubuntu"
  ssh_private_key = file("~/.ssh/id_ed25519")

  hosts = [
    { name = "oficina-1", host = "192.168.1.20" },
    { name = "oficina-2", host = "192.168.1.21", user = "admin", port = 2222 },
  ]

  node_env = {
    PIAP_MAX_MEMORY_PERCENT = "70"
  }
}
```

Con un servidor de salto: `bastion = { host = "bastion.ejemplo.com", user = "ubuntu" }` (usa la misma llave, o `bastion_private_key`). Sin `ssh_private_key` se usa el agente SSH.

## Qué hace en cada máquina

1. Sube el token a `/etc/piap/token-source` (solo root) a través de una carpeta temporal privada que se borra al terminar. El token no aparece en el plan, en los outputs ni en los logs.
2. Instala Docker desde el repositorio oficial si no está y lo deja activo.
3. Con GPU, comprueba `nvidia-smi`, instala NVIDIA Container Toolkit y configura el runtime de Docker.
4. Escribe los mismos archivos que las máquinas nuevas de los módulos de nube (`piap-node.service`, `piap-node-prepare`, `piap-node-run`, `piap-node-update`), arranca el servicio y espera a que quede corriendo.

Cambiar `image_version`, `node_env`, `gpu` o el token vuelve a aplicar la instalación. Quitar una máquina de `hosts` detiene y desactiva el nodo en ella y borra sus archivos; el volumen `piap-data` queda. Para actualizar la versión sin Terraform también sirve `sudo piap-node-update 0.2.0-cpu`.

## Variables

| Variable | Por defecto | Qué hace |
| --- | --- | --- |
| `piap_token` | (obligatoria, sensible) | Token para servidores `piap_st_...` con `pull` y `computers`. |
| `hosts` | (obligatoria) | Lista de `{ host, name, user, port }`. Sin `name`, la máquina se llama `<name>-<posición>`. |
| `name` | `piap-node` | Prefijo para las máquinas sin `name`. |
| `ssh_user` | `root` | Usuario SSH por defecto. |
| `ssh_private_key` | `null` (sensible) | Contenido de la llave privada; `null` usa el agente SSH. |
| `bastion` / `bastion_private_key` | `null` | Servidor de salto opcional. |
| `gpu` / `variant` | `false` / `null` | GPU NVIDIA (variante `cuda`). |
| `image_version` | `0.1.0` | Versión fija; el tag es `<version>-<variante>`. |
| `node_env` | `{}` | Ajustes documentados del contenedor (`PIAP_MAX_MEMORY_PERCENT`, `PIAP_DISK_GB`, `PIAP_HOURS`, `TZ`, `HTTPS_PROXY`, ...). |
| `publish_metrics_port` | `true` | Publica 9090 solo en `127.0.0.1` de cada máquina. |
