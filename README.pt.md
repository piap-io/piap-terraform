# piap-terraform

[Español](README.md) | [English](README.en.md) | **Português**

Módulos de Terraform para implantar computadores do piap (a imagem oficial `registry.piap.io/piap/node`) em computação nova ou na que você já tem: máquinas virtuais novas na AWS, Google Cloud, Azure e Oracle Cloud, node pools novos no seu cluster, um cluster Kubernetes que já existe (em qualquer nuvem ou on-premise) ou máquinas e servidores que já existem, por SSH.

Cada máquina ou pod aparece na sua Conta, em Meus computadores, como um computador com a etiqueta Servidor. O guia de referência é a documentação pública para developers: https://piap.io/developers

## Qual módulo usar

Não é preciso clonar este repositório: no seu código Terraform, aponte `source` para o GitHub com uma versão fixa (`ref`) e passe só as variáveis. O `terraform init` baixa o módulo para você.

| O que você tem | Módulo | O que faz |
| --- | --- | --- |
| Uma conta de nuvem e você quer máquinas novas | `//modules/aws`, `//modules/gcp`, `//modules/azure` ou `//modules/oci` | Cria as máquinas virtuais (com ou sem GPU), guarda o token no gerenciador de segredos da nuvem e deixa o nó rodando. |
| Um cluster na nuvem e você quer nós novos para o piap | O módulo da sua nuvem com `eks`, `gke`, `aks` ou `oke` | Cria um node pool no seu cluster e instala o chart oficial nele. |
| Um cluster Kubernetes que já existe, em qualquer nuvem ou on-premise (EKS, GKE, AKS, OKE, k3s, RKE2, ...) | `//modules/kubernetes` | Instala o chart oficial nos nós que você já tem, sem criar nada na nuvem. |
| Máquinas virtuais ou servidores que já existem, em qualquer nuvem ou on-premise | `//modules/existing-hosts` | Conecta por SSH e instala o Docker, o NVIDIA Container Toolkit quando há GPU e o serviço do nó. |

Máquinas novas na AWS (e, se quiser, um node pool novo no seu cluster EKS):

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
    cluster_name   = "my-cluster"
    instance_types = ["g5.2xlarge"]
    node_count     = 2
    replicas       = 2
    storage_class  = "gp3"
  }
}
```

Para outra nuvem, troque o caminho: `//modules/gcp`, `//modules/azure` ou `//modules/oci` (as variáveis estão na tabela abaixo, no README de cada módulo e em `examples/<nuvem>/`).

Um cluster Kubernetes que já existe (configure os providers com o seu kubeconfig):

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

Máquinas ou servidores que já existem (root ou um usuário com sudo sem senha):

```hcl
module "piap_node" {
  source = "github.com/piap-io/piap-terraform//modules/existing-hosts?ref=v0.1.0"

  piap_token      = var.piap_token
  ssh_user        = "ubuntu"
  ssh_private_key = file("~/.ssh/id_ed25519")
  gpu             = false

  hosts = [
    { name = "escritorio-1", host = "192.168.1.20" },
    { name = "escritorio-2", host = "192.168.1.21", user = "admin", port = 2222 },
  ]
}
```

E em todos os casos:

```bash
read -rs TF_VAR_piap_token && export TF_VAR_piap_token
terraform init
terraform apply
```

Para atualizar, suba o `ref` para uma versão nova e rode `terraform init -upgrade`. Fixe sempre uma versão: não use `main`.

## O que implanta

| Módulo | Máquinas virtuais | Kubernetes (opcional) |
| --- | --- | --- |
| `modules/aws` | EC2 com Ubuntu 24.04, token no Secrets Manager, role de instância que só pode ler esse segredo, security group sem regras de entrada e saída só pela 443 | Managed node group em um cluster EKS existente (AMI AL2023 padrão ou NVIDIA) e o chart oficial |
| `modules/gcp` | Compute Engine com Ubuntu 24.04, GPU opcional (`guest_accelerator` ou famílias com GPU incluída), token no Secret Manager, conta de serviço própria, firewall que nega toda entrada e toda saída exceto 443 | Node pool em um cluster GKE existente, com instalação de drivers do GKE, e o chart oficial |
| `modules/azure` | VM Linux com Ubuntu 24.04, token no Key Vault, identidade gerenciada com permissão só de leitura do segredo, NSG que nega toda entrada e toda saída exceto 443 | Node pool em um cluster AKS existente, device plugin da NVIDIA e o chart oficial |
| `modules/oci` | Instância de computação (Flex, GPU ou Arm) com Ubuntu 24.04, token no OCI Vault, dynamic group e política que só leem esse segredo, NSG com uma única regra de saída pela 443 | Node pool em um cluster OKE existente e o chart oficial |
| `modules/kubernetes` | | Cluster que já existe, em qualquer nuvem ou on-premise: Secrets do token e de download, chart oficial e, opcionalmente, o device plugin da NVIDIA. Não cria nós |
| `modules/existing-hosts` | Máquinas ou servidores que já existem, por SSH (Debian, Ubuntu ou família RHEL): Docker, NVIDIA Container Toolkit com GPU e a mesma unidade systemd das máquinas novas | |
| `modules/node-cloud-init` | Interno: gera o cloud-init comum e os arquivos do serviço (Docker, NVIDIA Container Toolkit, unidade systemd) | |
| `modules/piap-chart` | | Interno: Secrets do token e de download, chart `oci://registry.piap.io/piap/charts/node` e, opcionalmente, o device plugin da NVIDIA |

Em `examples/<nuvem>/` há um módulo raiz mínimo por nuvem que também cria a rede de saída (VPC padrão na AWS, VPC com Cloud NAT no Google Cloud, VNet com NAT gateway no Azure, VCN com NAT gateway na OCI). `examples/kubernetes/` e `examples/existing-hosts/` usam o que você já tem.

## Como funciona em uma máquina virtual

1. O Terraform guarda o token no gerenciador de segredos da nuvem. O token nunca vai no user-data, nas tags nem nos outputs.
2. O cloud-init instala o Docker a partir do repositório oficial do Docker e, com GPU, o driver da NVIDIA (branch `570-server` por padrão; a documentação pede 531 ou posterior) e o NVIDIA Container Toolkit, e configura o runtime do Docker com `nvidia-ctk`. Se instalou o driver, reinicia uma vez.
3. A unidade `piap-node.service` do systemd, a cada início:
   - lê o token do gerenciador de segredos com a identidade da máquina e o grava em `/etc/piap/token` (dono 65532, modo 0400);
   - entra no registry com `docker login registry.piap.io -u token --password-stdin`;
   - baixa a imagem só se ela não estiver presente (para não gastar o limite diário de downloads);
   - executa o contêiner com as opções da documentação: `--read-only --tmpfs /tmp`, `--stop-timeout 90`, volume `piap-data` em `/data`, o token como arquivo com `PIAP_TOKEN_FILE`, `--gpus all` com a variante `cuda` e a porta 9090 publicada só em `127.0.0.1`.
4. O systemd substitui `--restart unless-stopped`: reinicia o contêiner se ele falhar, exceto com os códigos de saída 2 (configuração inválida) e 3 (token rejeitado), que segundo a documentação não se resolvem reiniciando.

Trocar o token: crie um novo na Conta, atualize `piap_token` e aplique (o Terraform muda o segredo, não as máquinas), reinicie o serviço em cada máquina (`sudo systemctl restart piap-node`) e revogue o token anterior.

Atualizar a versão em uma máquina em funcionamento: `sudo piap-node-update 0.2.0-cpu` (ou `-cuda`). Baixa a tag nova e reinicia o serviço; o desligamento ordenado devolve os pedidos em andamento à rede e a sua reputação continua intacta. Mudar `image_version` no Terraform muda o cloud-init: na AWS e no Azure isso substitui as máquinas; nas outras nuvens pode ficar como uma mudança de metadados sem efeito em uma máquina em funcionamento, então para máquinas em funcionamento use `piap-node-update`.

## Requisitos

- Terraform 1.9 ou posterior (ou Docker, para validar com a imagem oficial).
- Um token para servidores com os escopos `pull` e `computers` (Conta, seção Tokens para servidores). Passe por variável de ambiente, nunca em um arquivo do repositório:

```bash
  read -rs TF_VAR_piap_token && export TF_VAR_piap_token
  ```

- Saída por HTTPS (443) para `api.piap.io`, `models.piap.io` e `registry.piap.io` (ou `staging-*` com `PIAP_NETWORK=lab`). Nenhuma porta de entrada é necessária. Os pacotes do sistema vêm dos espelhos HTTPS do Ubuntu, do Docker e da NVIDIA, então a máquina também não precisa da porta 80.
- Relógio sincronizado por NTP (o cloud-init ativa `timedatectl set-ntp true`).
- Disco: o disco de inicialização guarda o sistema, o Docker e o volume `/data`; o mínimo aceito é 80 GB (60 GB ou mais para `/data`, como pede a documentação). `PIAP_DISK_GB` deve ficar abaixo do espaço de `/data`.

## Início rápido a partir de um clone

```bash
cd examples/aws
cp terraform.tfvars.example terraform.tfvars
read -rs TF_VAR_piap_token && export TF_VAR_piap_token
terraform init
terraform apply
```

## Variáveis comuns dos módulos de nuvem

| Variável | Padrão | O que faz |
| --- | --- | --- |
| `name` | `piap-node` | Prefixo dos recursos; os computadores se chamam `<name>-0`, `<name>-1`, ... (`PIAP_NAME`). |
| `piap_token` | (obrigatória, sensível) | Token para servidores `piap_st_...` com `pull` e `computers`. |
| `gpu` | `false` | GPU NVIDIA; escolhe a variante `cuda`. |
| `variant` | `null` | `cpu` ou `cuda`; `null` deduz a partir de `gpu`. |
| `image_version` | `0.1.0` | Versão fixa; a tag é `<version>-<variante>`. Vazio usa a tag flutuante (`cpu` ou `cuda`). Também fixa a versão do chart. |
| `node_env` | `{}` | Variáveis documentadas do contêiner: `PIAP_NETWORK`, `PIAP_MODELS`, `PIAP_MAX_MEMORY_PERCENT`, `PIAP_DISK_GB`, `PIAP_MAX_CONCURRENT`, `PIAP_DAILY_TOKENS`, `PIAP_HOURS`, `PIAP_DAYS`, `TZ`, `PIAP_YIELD`, `PIAP_OWN_USE`, `PIAP_NETWORKS`, `PIAP_LOCATION`, `PIAP_REGION`, `PIAP_GRACE_SECONDS`, `PIAP_LOG_FORMAT`, `PIAP_LOG_LEVEL`, `PIAP_ACCELERATION`, `HTTPS_PROXY`, `NO_PROXY`. O módulo cuida de `PIAP_TOKEN_FILE` e `PIAP_NAME`. |
| `instance_count` | `1` | Quantidade de máquinas (um contêiner por máquina). `0` não cria nenhuma. |
| `architecture` | `amd64` | `amd64` ou `arm64` (as variantes `cpu` e `cuda` existem para as duas). |
| `root_disk_size_gb` | `100` | Disco de inicialização (mínimo 80). |
| `install_nvidia_driver` | `true` | Com GPU, instala o driver se a imagem não o trouxer. |
| `nvidia_driver_branch` | `570` | Branch do driver de servidor da NVIDIA (531 ou posterior). |
| `publish_metrics_port` | `true` | Publica a 9090 só em `127.0.0.1` da máquina. |

A região vem da variável `region` (AWS e OCI), `region`/`zone` (Google Cloud) ou `location` (Azure). O tamanho é escolhido com `instance_type`, `machine_type`, `vm_size` ou `shape`, conforme a nuvem. Cada módulo tem o seu README com as variáveis próprias e a parte de Kubernetes.

## Node pools novos no seu cluster

Cada módulo de nuvem pode criar um node pool em um cluster existente (`eks`, `gke`, `aks`, `oke`) e instalar o chart oficial com:

- os Secrets `piap-token` e `piap-registry` criados pelo Terraform (`token.existingSecret` e `registry.pullSecret.name`), para que o token não fique nos valores do release;
- `kind: StatefulSet`, volume de `60Gi` em `/data`, NetworkPolicy do chart ativada (saída só pela 443 e DNS);
- `nodeSelector` `piap-node/pool=<name>` e, exceto no OKE, o taint `piap-node/dedicated=true:NoSchedule` no node pool com a sua toleration;
- com GPU, a variante `cuda`, `gpu.enabled` e a etiqueta `nvidia.com/gpu.present=true` nos nós.

Os providers `helm` e `kubernetes` são configurados no seu módulo raiz (os exemplos mostram como para cada nuvem). O token fica no estado do Terraform como qualquer Secret gerenciado com Terraform: guarde o estado em um backend criptografado e com acesso restrito.

## Um cluster que já existe

`modules/kubernetes` instala o piap nos nós que o seu cluster já tem. Serve para EKS, GKE, AKS, OKE, k3s, RKE2 ou um cluster próprio on-premise.

- Você configura os providers `helm` e `kubernetes` (kubeconfig, ou os dados do cluster da sua nuvem) no seu módulo raiz.
- É preciso uma StorageClass para `/data` (`storage_class`; `null` usa a padrão do cluster). On-premise servem local-path, Longhorn, Ceph ou a que você tiver.
- Com GPU NVIDIA (`gpu = true`), os nós precisam do driver e do device plugin. Se o seu cluster não tem o device plugin nem o GPU Operator, use `install_nvidia_device_plugin = true`. Com `node_selector` e `tolerations` você escolhe em quais nós ele roda.
- `node_env` usa os mesmos nomes do Docker; o módulo os transforma em valores do chart.
- Veja `modules/kubernetes/README.md` para todas as variáveis.

## Máquinas ou servidores que já existem

`modules/existing-hosts` instala o nó em máquinas Linux que você já tem, em qualquer nuvem ou on-premise, conectando por SSH:

1. Envia o token para um arquivo que só o root pode ler (`/etc/piap/token-source`), por uma pasta temporária privada. O token não aparece no plano, nos outputs nem nos logs.
2. Instala o Docker a partir do repositório oficial se ele não estiver presente (Debian, Ubuntu e derivadas, ou a família RHEL: RHEL, Rocky, Alma, Fedora).
3. Com GPU, verifica se o `nvidia-smi` funciona (o driver da NVIDIA 531 ou posterior deve estar instalado) e instala o NVIDIA Container Toolkit.
4. Grava os mesmos arquivos que as máquinas novas usam (a unidade `piap-node.service`, `piap-node-update`, ...), inicia o serviço e espera até ele ficar rodando.

Mudar a versão, `node_env` ou o token aplica a instalação de novo em cada máquina. Tirar uma máquina de `hosts` para e desativa o nó nela; o volume `piap-data` fica, então se você a adicionar de novo ela não baixa os modelos outra vez. Dê um `name` a cada máquina para que ele não mude se você reordenar a lista. O usuário SSH deve ser root ou ter sudo sem senha. Para frotas grandes ou se você já usa Ansible, também existe o [piap-ansible](https://github.com/piap-io/piap-ansible).

## Validação

Sem instalar o Terraform, com Docker:

```bash
./scripts/validate.sh
```

Executa `terraform fmt -recursive -check` e, para cada exemplo (também `kubernetes` e `existing-hosts`), `terraform init -backend=false` e `terraform validate` com a imagem `hashicorp/terraform:latest`.

## Segurança

- Nenhuma regra de entrada em nenhuma nuvem. No Google Cloud e no Azure, além disso, toda entrada e toda saída que não seja 443 é negada explicitamente.
- Em máquinas novas, o token fica no gerenciador de segredos e a identidade de cada máquina só pode ler esse segredo. Em máquinas existentes, ele fica em um arquivo que só o root pode ler. Todas as variáveis do token são `sensitive` e nenhum output contém o seu valor.
- O contêiner roda como o usuário 65532, sem root, com sistema de arquivos somente leitura, como indica a documentação.
- IMDSv2 obrigatório na AWS; OS Login e bloqueio das chaves SSH do projeto no Google Cloud; autenticação por senha desativada no Azure.
- Coloque os servidores em uma rede separada dos seus sistemas internos (os exemplos criam uma rede dedicada).

## Pendências (TODO)

Coisas que a documentação pública não especifica e que este repositório deixa em aberto:

- TODO: as variantes `rocm` (AMD) e `vulkan` (AMD e Intel) existem na documentação, mas estes módulos só aceitam `cpu` e `cuda`, porque as nuvens cobertas oferecem GPU NVIDIA. Para AMD ou Intel no Kubernetes use `extra_values` do chart (`image.variant`, `gpu.vendor`, `gpu.supplementalGroups`).
- TODO: a documentação não publica a lista de versões da imagem nem do chart além de `0.1.0`; confira a versão vigente antes de fixar `image_version`.
- TODO: a documentação não indica uma AMI ou imagem de VM oficial do piap; usa-se o Ubuntu 24.04 LTS da Canonical.
- TODO: a documentação recomenda verificar a assinatura da imagem com cosign; estes módulos não fazem isso na máquina. No Kubernetes você pode aplicar a política de admissão do guia de Atualizações.

## Licença

Apache-2.0. Veja [LICENSE](LICENSE).
