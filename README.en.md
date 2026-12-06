# piap-terraform

[Español](README.md) | **English** | [Português](README.pt.md)

Terraform modules to deploy piap computers (the official image `registry.piap.io/piap/node`) on new compute or on the compute you already have: new virtual machines on AWS, Google Cloud, Azure and Oracle Cloud, new node pools in your cluster, a Kubernetes cluster that already exists (in any cloud or on-premises) or machines and servers that already exist, over SSH.

Each machine or pod shows up in your Account, under My computers, as a computer with the Server label. The reference guide is the public developer documentation: https://piap.io/developers

## Which module to use

You do not need to clone this repository: in your Terraform code, point `source` to GitHub with a pinned version (`ref`) and pass only the variables. `terraform init` downloads the module for you.

| What you have | Module | What it does |
| --- | --- | --- |
| A cloud account and you want new machines | `//modules/aws`, `//modules/gcp`, `//modules/azure` or `//modules/oci` | Creates the virtual machines (with or without a GPU), stores the token in the cloud secret manager and leaves the node running. |
| A cluster in the cloud and you want new nodes for piap | The module of your cloud with `eks`, `gke`, `aks` or `oke` | Creates a node pool in your cluster and installs the official chart on it. |
| A Kubernetes cluster that already exists, in any cloud or on-premises (EKS, GKE, AKS, OKE, k3s, RKE2, ...) | `//modules/kubernetes` | Installs the official chart on the nodes you already have, without creating anything in the cloud. |
| Virtual machines or servers that already exist, in any cloud or on-premises | `//modules/existing-hosts` | Connects over SSH and installs Docker, NVIDIA Container Toolkit when there is a GPU, and the node service. |

New machines on AWS (and, if you want, a new node pool in your EKS cluster):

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

For another cloud change the path: `//modules/gcp`, `//modules/azure` or `//modules/oci` (their variables are in the table below, in each module README and in `examples/<cloud>/`).

A Kubernetes cluster that already exists (configure the providers with your kubeconfig):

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

Machines or servers that already exist (root or a user with passwordless sudo):

```hcl
module "piap_node" {
  source = "github.com/piap-io/piap-terraform//modules/existing-hosts?ref=v0.1.0"

  piap_token      = var.piap_token
  ssh_user        = "ubuntu"
  ssh_private_key = file("~/.ssh/id_ed25519")
  gpu             = false

  hosts = [
    { name = "office-1", host = "192.168.1.20" },
    { name = "office-2", host = "192.168.1.21", user = "admin", port = 2222 },
  ]
}
```

And in every case:

```bash
read -rs TF_VAR_piap_token && export TF_VAR_piap_token
terraform init
terraform apply
```

To update, raise `ref` to a new version and run `terraform init -upgrade`. Always pin a version: do not use `main`.

## What it deploys

| Module | Virtual machines | Kubernetes (optional) |
| --- | --- | --- |
| `modules/aws` | EC2 with Ubuntu 24.04, token in Secrets Manager, instance role that can only read that secret, security group with no inbound rules and outbound only on 443 | Managed node group in an existing EKS cluster (standard or NVIDIA AL2023 AMI) and the official chart |
| `modules/gcp` | Compute Engine with Ubuntu 24.04, optional GPU (`guest_accelerator` or families with a built-in GPU), token in Secret Manager, own service account, firewall that denies all inbound and all outbound except 443 | Node pool in an existing GKE cluster, with GKE driver installation, and the official chart |
| `modules/azure` | Linux VM with Ubuntu 24.04, token in Key Vault, managed identity with read-only access to the secret, NSG that denies all inbound and all outbound except 443 | Node pool in an existing AKS cluster, NVIDIA device plugin and the official chart |
| `modules/oci` | Compute instance (Flex, GPU or Arm) with Ubuntu 24.04, token in OCI Vault, dynamic group and policy that only read that secret, NSG with a single outbound rule on 443 | Node pool in an existing OKE cluster and the official chart |
| `modules/kubernetes` | | Cluster that already exists, in any cloud or on-premises: token and pull Secrets, official chart and, optionally, the NVIDIA device plugin. Creates no nodes |
| `modules/existing-hosts` | Machines or servers that already exist, over SSH (Debian, Ubuntu or the RHEL family): Docker, NVIDIA Container Toolkit with a GPU and the same systemd unit as new machines | |
| `modules/node-cloud-init` | Internal: renders the shared cloud-init and the service files (Docker, NVIDIA Container Toolkit, systemd unit) | |
| `modules/piap-chart` | | Internal: token and pull Secrets, chart `oci://registry.piap.io/piap/charts/node` and, optionally, the NVIDIA device plugin |

`examples/<cloud>/` has a minimal root module per cloud that also creates the outbound network (default VPC on AWS, VPC with Cloud NAT on Google Cloud, VNet with NAT gateway on Azure, VCN with NAT gateway on OCI). `examples/kubernetes/` and `examples/existing-hosts/` use what you already have.

## How it works on a virtual machine

1. Terraform stores the token in the cloud secret manager. The token never goes in the user data, tags or outputs.
2. cloud-init installs Docker from the official Docker repository and, with a GPU, the NVIDIA driver (branch `570-server` by default; the documentation requires 531 or later) and NVIDIA Container Toolkit, and configures the Docker runtime with `nvidia-ctk`. If it installed the driver, it reboots once.
3. The systemd unit `piap-node.service`, on every start:
   - reads the token from the secret manager with the machine identity and writes it to `/etc/piap/token` (owner 65532, mode 0400);
   - logs in to the registry with `docker login registry.piap.io -u token --password-stdin`;
   - pulls the image only when it is not present (so it does not use up the daily pull limit);
   - runs the container with the documented options: `--read-only --tmpfs /tmp`, `--stop-timeout 90`, volume `piap-data` on `/data`, the token as a file with `PIAP_TOKEN_FILE`, `--gpus all` with the `cuda` variant and port 9090 published only on `127.0.0.1`.
4. systemd replaces `--restart unless-stopped`: it restarts the container when it fails, except with exit codes 2 (invalid configuration) and 3 (token rejected), which according to the documentation restarting does not fix.

Rotate the token: create a new one in the Account, update `piap_token` and apply (Terraform changes the secret, not the machines), restart the service on each machine (`sudo systemctl restart piap-node`) and revoke the old token.

Update the version on a running machine: `sudo piap-node-update 0.2.0-cpu` (or `-cuda`). It pulls the new tag and restarts the service; the graceful shutdown returns in-flight requests to the network and your reputation stays intact. Changing `image_version` in Terraform changes the cloud-init: on AWS and Azure that replaces the machines; on the other clouds it may be a metadata change with no effect on a running machine, so for running machines use `piap-node-update`.

## Requirements

- Terraform 1.9 or later (or Docker, to validate with the official image).
- A server token with the `pull` and `computers` scopes (Account, Server tokens section). Pass it through an environment variable, never in a repository file:

```bash
  read -rs TF_VAR_piap_token && export TF_VAR_piap_token
  ```

- Outbound HTTPS (443) to `api.piap.io`, `models.piap.io` and `registry.piap.io` (or `staging-*` with `PIAP_NETWORK=lab`). No inbound port is needed. System packages come from the HTTPS mirrors of Ubuntu, Docker and NVIDIA, so the machine does not need port 80 either.
- Clock synchronized by NTP (cloud-init runs `timedatectl set-ntp true`).
- Disk: the boot disk holds the system, Docker and the `/data` volume; the minimum accepted is 80 GB (60 GB or more for `/data`, as the documentation requires). `PIAP_DISK_GB` must stay below the space of `/data`.

## Quick start from a clone

```bash
cd examples/aws
cp terraform.tfvars.example terraform.tfvars
read -rs TF_VAR_piap_token && export TF_VAR_piap_token
terraform init
terraform apply
```

## Common variables of the cloud modules

| Variable | Default | What it does |
| --- | --- | --- |
| `name` | `piap-node` | Resource prefix; the computers are named `<name>-0`, `<name>-1`, ... (`PIAP_NAME`). |
| `piap_token` | (required, sensitive) | Server token `piap_st_...` with `pull` and `computers`. |
| `gpu` | `false` | NVIDIA GPU; picks the `cuda` variant. |
| `variant` | `null` | `cpu` or `cuda`; `null` derives it from `gpu`. |
| `image_version` | `0.1.0` | Pinned version; the tag is `<version>-<variant>`. Empty uses the floating tag (`cpu` or `cuda`). It also pins the chart version. |
| `node_env` | `{}` | Documented container variables: `PIAP_NETWORK`, `PIAP_MODELS`, `PIAP_MAX_MEMORY_PERCENT`, `PIAP_DISK_GB`, `PIAP_MAX_CONCURRENT`, `PIAP_DAILY_TOKENS`, `PIAP_HOURS`, `PIAP_DAYS`, `TZ`, `PIAP_YIELD`, `PIAP_OWN_USE`, `PIAP_NETWORKS`, `PIAP_LOCATION`, `PIAP_REGION`, `PIAP_GRACE_SECONDS`, `PIAP_LOG_FORMAT`, `PIAP_LOG_LEVEL`, `PIAP_ACCELERATION`, `HTTPS_PROXY`, `NO_PROXY`. The module manages `PIAP_TOKEN_FILE` and `PIAP_NAME`. |
| `instance_count` | `1` | Number of machines (one container per machine). `0` creates none. |
| `architecture` | `amd64` | `amd64` or `arm64` (the `cpu` and `cuda` variants exist for both). |
| `root_disk_size_gb` | `100` | Boot disk (minimum 80). |
| `install_nvidia_driver` | `true` | With a GPU, installs the driver when the image does not include it. |
| `nvidia_driver_branch` | `570` | NVIDIA server driver branch (531 or later). |
| `publish_metrics_port` | `true` | Publishes 9090 only on `127.0.0.1` of the machine. |

The region comes from the `region` variable (AWS and OCI), `region`/`zone` (Google Cloud) or `location` (Azure). The size is chosen with `instance_type`, `machine_type`, `vm_size` or `shape` depending on the cloud. Each module has its own README with its variables and the Kubernetes part.

## New node pools in your cluster

Each cloud module can create a node pool in an existing cluster (`eks`, `gke`, `aks`, `oke`) and install the official chart with:

- the `piap-token` and `piap-registry` Secrets created by Terraform (`token.existingSecret` and `registry.pullSecret.name`), so the token does not end up in the release values;
- `kind: StatefulSet`, a `60Gi` volume on `/data`, the chart NetworkPolicy enabled (outbound only on 443 and DNS);
- `nodeSelector` `piap-node/pool=<name>` and, except on OKE, the taint `piap-node/dedicated=true:NoSchedule` on the node pool with its toleration;
- with a GPU, the `cuda` variant, `gpu.enabled` and the label `nvidia.com/gpu.present=true` on the nodes.

The `helm` and `kubernetes` providers are configured in your root module (the examples show how for each cloud). The token is stored in the Terraform state like any Secret managed with Terraform: keep the state in an encrypted backend with restricted access.

## A cluster that already exists

`modules/kubernetes` installs piap on the nodes your cluster already has. It works with EKS, GKE, AKS, OKE, k3s, RKE2 or your own on-premises cluster.

- You configure the `helm` and `kubernetes` providers (kubeconfig, or your cloud cluster data) in your root module.
- You need a StorageClass for `/data` (`storage_class`; `null` uses the cluster default). On-premises, local-path, Longhorn, Ceph or the one you have all work.
- With NVIDIA GPUs (`gpu = true`), the nodes need the driver and the device plugin. If your cluster has neither the device plugin nor the GPU Operator, use `install_nvidia_device_plugin = true`. With `node_selector` and `tolerations` you choose which nodes it runs on.
- `node_env` uses the same names as Docker; the module turns them into chart values.
- See `modules/kubernetes/README.md` for all variables.

## Machines or servers that already exist

`modules/existing-hosts` installs the node on Linux machines you already have, in any cloud or on-premises, over SSH:

1. Uploads the token to a file only root can read (`/etc/piap/token-source`), through a private temporary folder. The token does not appear in the plan, outputs or logs.
2. Installs Docker from the official repository when it is missing (Debian, Ubuntu and derivatives, or the RHEL family: RHEL, Rocky, Alma, Fedora).
3. With a GPU, checks that `nvidia-smi` works (the NVIDIA driver 531 or later must be installed) and installs NVIDIA Container Toolkit.
4. Writes the same files new machines use (the `piap-node.service` unit, `piap-node-update`, ...), starts the service and waits until it runs.

Changing the version, `node_env` or the token applies the installation again on each machine. Removing a machine from `hosts` stops and disables the node on it; the `piap-data` volume stays, so if you add it back it does not download the models again. Give each machine a `name` so it does not change if you reorder the list. The SSH user must be root or have passwordless sudo. For large fleets or if you already use Ansible, there is also [piap-ansible](https://github.com/piap-io/piap-ansible).

## Validation

Without installing Terraform, with Docker:

```bash
./scripts/validate.sh
```

It runs `terraform fmt -recursive -check` and, for each example (also `kubernetes` and `existing-hosts`), `terraform init -backend=false` and `terraform validate` with the `hashicorp/terraform:latest` image.

## Security

- No inbound rule on any cloud. On Google Cloud and Azure all inbound and all outbound other than 443 is also explicitly denied.
- On new machines, the token lives in the secret manager and each machine identity can only read that secret. On existing machines, it is kept in a file only root can read. All token variables are `sensitive` and no output contains its value.
- The container runs as user 65532, not root, with a read-only file system, as the documentation says.
- IMDSv2 required on AWS; OS Login and blocked project SSH keys on Google Cloud; password authentication disabled on Azure.
- Put the servers on a network separate from your internal systems (the examples create a dedicated network).

## Open items (TODO)

Things the public documentation does not specify and that this repository leaves open:

- TODO: the `rocm` (AMD) and `vulkan` (AMD and Intel) variants exist in the documentation, but these modules only support `cpu` and `cuda`, because the clouds covered offer NVIDIA GPUs. For AMD or Intel on Kubernetes use the chart `extra_values` (`image.variant`, `gpu.vendor`, `gpu.supplementalGroups`).
- TODO: the documentation does not publish the list of image or chart versions beyond `0.1.0`; check the current version before pinning `image_version`.
- TODO: the documentation does not name an official piap AMI or VM image; Canonical Ubuntu 24.04 LTS is used.
- TODO: the documentation recommends verifying the image signature with cosign; these modules do not do it on the machine. On Kubernetes you can apply the admission policy from the Updates guide.

## License

Apache-2.0. See [LICENSE](LICENSE).
