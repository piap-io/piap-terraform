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

variable "project_id" {
  description = "Google Cloud project ID."
  type        = string
}

variable "region" {
  description = "Region of the subnetwork and the Secret Manager location policy."
  type        = string
}

variable "zone" {
  description = "Zone for the VMs (pick one where your GPU type is available)."
  type        = string
}

variable "machine_type" {
  description = "Machine type. GPU machine families with built-in GPUs (g2, a2, a3) need no gpu_type."
  type        = string
  default     = "n2-standard-4"
}

variable "gpu_type" {
  description = "Accelerator type to attach (for example nvidia-tesla-t4 or nvidia-l4). Null for none or for machine types with built-in GPUs."
  type        = string
  default     = null
}

variable "gpu_count" {
  description = "Number of accelerators attached when gpu_type is set."
  type        = number
  default     = 1
}

variable "network" {
  description = "VPC network (name or self link) where the firewall rules are created."
  type        = string
}

variable "subnetwork" {
  description = "Subnetwork (name or self link) for the VMs. Without public IPs it needs Cloud NAT or an egress proxy."
  type        = string
}

variable "assign_public_ip" {
  description = "Attach an ephemeral public IP (egress only; ingress is denied by a firewall rule)."
  type        = bool
  default     = false
}

variable "labels" {
  description = "Labels added to every resource."
  type        = map(string)
  default     = {}
}

variable "gke" {
  description = "Optional GKE node pool in an existing cluster, plus the official piap Helm chart (requires the helm and kubernetes providers configured for the cluster)."
  type = object({
    enabled                      = optional(bool, false)
    cluster                      = optional(string)
    location                     = optional(string)
    machine_type                 = optional(string, "n2-standard-8")
    gpu_type                     = optional(string)
    gpu_count                    = optional(number, 1)
    node_count                   = optional(number, 1)
    disk_size_gb                 = optional(number, 100)
    spot                         = optional(bool, false)
    dedicated                    = optional(bool, true)
    install_chart                = optional(bool, true)
    namespace                    = optional(string, "piap")
    replicas                     = optional(number, 1)
    storage_class                = optional(string)
    persistence_size             = optional(string, "60Gi")
    network_policy               = optional(bool, true)
    install_nvidia_device_plugin = optional(bool, false)
    extra_values                 = optional(list(string), [])
  })
  default = {}

  validation {
    condition     = !var.gke.enabled || (var.gke.cluster != null && var.gke.location != null)
    error_message = "gke.cluster and gke.location are required when gke.enabled is true."
  }
}
