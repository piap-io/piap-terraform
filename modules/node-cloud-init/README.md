# Módulo `node-cloud-init`

Módulo interno que genera el documento cloud-init común a todas las nubes. No crea recursos.

## Qué hace el cloud-init

- Cambia los espejos de paquetes de Ubuntu a HTTPS, para que la máquina solo necesite salida por 443.
- Instala Docker Engine desde el repositorio oficial de Docker.
- Con la variante `cuda`: instala el driver de NVIDIA con `ubuntu-drivers` si `nvidia-smi` no responde (y reinicia una vez), agrega el repositorio de NVIDIA Container Toolkit, lo instala y ejecuta `nvidia-ctk runtime configure --runtime=docker`.
- Escribe:
  - `/etc/piap/image`: la imagen a ejecutar (`registry.piap.io/piap/node:<version>-<variante>`).
  - `/etc/piap/node.env`: variables no secretas (`PIAP_NAME`, `PIAP_TOKEN_FILE` y `node_env`).
  - `/usr/local/sbin/piap-node-fetch-token`: lee el token del gestor de secretos (lo aporta cada módulo de nube).
  - `/usr/local/sbin/piap-node-prepare`: deja el token en `/etc/piap/token` (dueño 65532, modo 0400), hace `docker login registry.piap.io` y descarga la imagen si falta.
  - `/usr/local/sbin/piap-node-run`: `docker run` con las opciones de la documentación.
  - `/usr/local/sbin/piap-node-update <tag>`: descarga un tag nuevo y reinicia el servicio.
  - `/etc/systemd/system/piap-node.service`: reinicio automático salvo con los códigos de salida 2 y 3, tiempo de parada de 120 segundos (90 del contenedor más margen).

## Entradas

| Variable | Por defecto | Qué hace |
| --- | --- | --- |
| `node_name` | (obligatoria) | `PIAP_NAME`. |
| `variant` | `cpu` | `cpu` o `cuda`. |
| `image_repository` | `registry.piap.io/piap/node` | Repositorio de la imagen. |
| `image_version` | `0.1.0` | Versión; vacío usa el tag flotante. |
| `node_env` | `{}` | Variables documentadas del contenedor (sin el token). |
| `token_fetch_script` | (obligatoria) | Fragmento bash que imprime el token. |
| `install_nvidia_driver` | `true` | Instala el driver si falta. |
| `nvidia_driver_branch` | `570` | Rama del driver de servidor (531 o posterior). |
| `publish_metrics_port` | `true` | Publica 9090 en `127.0.0.1`. |

## Salidas

`user_data`, `user_data_base64`, `image`.

## Operación en la máquina

```bash
sudo systemctl status piap-node
sudo journalctl -u piap-node -f
sudo docker exec piap-node piap-node status
curl -s http://127.0.0.1:9090/readyz
sudo piap-node-update 0.2.0-cpu
```
