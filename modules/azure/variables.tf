variable "name" {
  description = "Prefix for every resource and for the node names shown in My computers."
  type        = string
  default     = "piap-node"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,30}[a-z0-9]$", var.name))
    error_message = "name must be 3-32 lowercase letters, digits or hyphens, starting with a letter."
  }
}

variable "piap_token" {
  description = "Server token (piap_st_...) with the pull and computers scopes. Never written to outputs."
  type        = string
  sensitive   = true

  validation {
    condition     = startswith(var.piap_token, "piap_st_")
    error_message = "piap_token must be a server token starting with piap_st_."
  }
}

variable "gpu" {
  description = "Use NVIDIA GPUs. Selects the cuda variant unless variant is set."
  type        = bool
  default     = false
}

variable "variant" {
  description = "Image variant: cpu or cuda. Null derives it from gpu."
  type        = string
  default     = null

  validation {
    condition     = var.variant == null || contains(["cpu", "cuda"], coalesce(var.variant, "cpu"))
    error_message = "variant must be cpu or cuda."
  }

  validation {
    condition     = !(var.gpu && var.variant == "cpu")
    error_message = "gpu = true requires the cuda variant."
  }
}

variable "image_version" {
  description = "Pinned image and chart version (for example 0.1.0). Empty string uses the floating image tag."
  type        = string
  default     = "0.1.0"
}

variable "node_env" {
  description = "Non-secret container environment variables documented by piap (PIAP_NETWORK, PIAP_MODELS, PIAP_MAX_MEMORY_PERCENT, PIAP_DISK_GB, PIAP_MAX_CONCURRENT, PIAP_HOURS, PIAP_DAYS, TZ, HTTPS_PROXY, NO_PROXY, ...)."
  type        = map(string)
  default     = {}
}

variable "instance_count" {
  description = "Number of virtual machines, one node container each. 0 creates none."
  type        = number
  default     = 1

  validation {
    condition     = var.instance_count >= 0 && floor(var.instance_count) == var.instance_count
    error_message = "instance_count must be a whole number, 0 or more."
  }
}

variable "architecture" {
  description = "CPU architecture of the VM image: amd64 or arm64 (cpu and cuda variants exist for both)."
  type        = string
  default     = "amd64"

  validation {
    condition     = contains(["amd64", "arm64"], var.architecture)
    error_message = "architecture must be amd64 or arm64."
  }
}

variable "root_disk_size_gb" {
  description = "Boot disk size. It holds the OS, Docker and the /data volume (60 GB or more for /data)."
  type        = number
  default     = 100

  validation {
    condition     = var.root_disk_size_gb >= 80
    error_message = "root_disk_size_gb must be 80 or more (OS plus 60 GB for /data)."
  }
}

variable "install_nvidia_driver" {
  description = "With GPU, install the NVIDIA server driver with ubuntu-drivers when the image has none (one reboot)."
  type        = bool
  default     = true
}

variable "nvidia_driver_branch" {
  description = "NVIDIA server driver branch (531 or later)."
  type        = string
  default     = "570"
}

variable "publish_metrics_port" {
  description = "Publish port 9090 (health, status, metrics) on 127.0.0.1 of the VM only."
  type        = bool
  default     = true
}

variable "resource_group_name" {
  description = "Existing resource group for every resource."
  type        = string
}

variable "location" {
  description = "Azure region (for example eastus2)."
  type        = string
}

variable "vm_size" {
  description = "VM size. Use an N-series NVIDIA size (NC, NV ads A10, ...) with gpu = true, or a Dpsv5/Epsv5 size with architecture = arm64."
  type        = string
  default     = "Standard_D4s_v5"
}

variable "zones" {
  description = "Availability zones for the VMs (round robin). Empty for no zone."
  type        = list(string)
  default     = []
}

variable "subnet_id" {
  description = "Subnet for the VMs. It needs outbound connectivity (NAT gateway, firewall or proxy) towards the piap hosts on 443."
  type        = string
}

variable "assign_public_ip" {
  description = "Attach a Standard public IP to each VM (egress only; inbound is denied by the NSG)."
  type        = bool
  default     = false
}

variable "admin_username" {
  description = "Local admin user of the VMs."
  type        = string
  default     = "piapadmin"
}

variable "admin_ssh_public_key" {
  description = "SSH public key for the admin user (Azure requires one; no inbound rule is created)."
  type        = string
}

variable "key_vault_name" {
  description = "Name of the Key Vault created for the token. Null generates one."
  type        = string
  default     = null
}

variable "tags" {
  description = "Tags added to every resource."
  type        = map(string)
  default     = {}
}

variable "aks" {
  description = "Optional AKS node pool in an existing cluster, plus the official piap Helm chart (requires the helm and kubernetes providers configured for the cluster)."
  type = object({
    enabled                      = optional(bool, false)
    cluster_id                   = optional(string)
    node_pool_name               = optional(string, "piap")
    vm_size                      = optional(string, "Standard_D8s_v5")
    node_count                   = optional(number, 1)
    disk_size_gb                 = optional(number, 128)
    subnet_id                    = optional(string)
    zones                        = optional(list(string))
    spot                         = optional(bool, false)
    dedicated                    = optional(bool, true)
    install_chart                = optional(bool, true)
    namespace                    = optional(string, "piap")
    replicas                     = optional(number, 1)
    storage_class                = optional(string)
    persistence_size             = optional(string, "60Gi")
    network_policy               = optional(bool, true)
    install_nvidia_device_plugin = optional(bool, true)
    extra_values                 = optional(list(string), [])
  })
  default = {}

  validation {
    condition     = !var.aks.enabled || var.aks.cluster_id != null
    error_message = "aks.cluster_id is required when aks.enabled is true."
  }

  validation {
    condition     = can(regex("^[a-z][a-z0-9]{0,11}$", var.aks.node_pool_name))
    error_message = "aks.node_pool_name must be 1-12 lowercase letters or digits, starting with a letter."
  }
}
