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

variable "region" {
  description = "OCI region identifier (for example us-ashburn-1), used by the VMs to read the token from Vault. It must match the provider region."
  type        = string
}

variable "tenancy_ocid" {
  description = "Tenancy OCID, where the dynamic group for the VMs is created."
  type        = string
}

variable "compartment_id" {
  description = "Compartment for the instances, the secret and the network security group."
  type        = string
}

variable "subnet_id" {
  description = "Subnet for the instances. Without public IPs it needs a NAT gateway or an egress proxy. Its security lists also apply: keep them without inbound rules."
  type        = string
}

variable "availability_domain_numbers" {
  description = "Availability domains (1-based) used round robin for the instances."
  type        = list(number)
  default     = [1]
}

variable "shape" {
  description = "Compute shape. Flex shapes use shape_ocpus and shape_memory_gbs. GPU examples: VM.GPU.A10.1, VM.GPU2.1, BM.GPU.A100-v2.8. Arm: VM.Standard.A1.Flex with architecture = arm64."
  type        = string
  default     = "VM.Standard.E5.Flex"
}

variable "shape_ocpus" {
  description = "OCPUs for Flex shapes."
  type        = number
  default     = 4
}

variable "shape_memory_gbs" {
  description = "Memory in GB for Flex shapes (16 GB or more recommended)."
  type        = number
  default     = 32
}

variable "image_id" {
  description = "Image override. Null uses the latest Canonical Ubuntu 24.04 platform image compatible with the shape."
  type        = string
  default     = null
}

variable "assign_public_ip" {
  description = "Assign a public IP (egress only; the NSG has no ingress rule)."
  type        = bool
  default     = false
}

variable "ssh_authorized_keys" {
  description = "Optional SSH public keys for the ubuntu user. No inbound rule is created."
  type        = string
  default     = null
}

variable "vault_id" {
  description = "Existing OCI Vault where the token secret is created. Required when instance_count > 0."
  type        = string
  default     = null
}

variable "kms_key_id" {
  description = "Master encryption key of that Vault. Required when instance_count > 0."
  type        = string
  default     = null
}

variable "create_iam" {
  description = "Create the dynamic group and policy that let the instances read the secret (needs tenancy-level IAM permissions)."
  type        = bool
  default     = true
}

variable "oci_cli_image" {
  description = "Container image used on the VM to read the token from Vault with the instance principal."
  type        = string
  default     = "ghcr.io/oracle/oci-cli:20261202"
}

variable "freeform_tags" {
  description = "Freeform tags added to every resource."
  type        = map(string)
  default     = {}
}

variable "oke" {
  description = "Optional OKE node pool in an existing cluster, plus the official piap Helm chart (requires the helm and kubernetes providers configured for the cluster)."
  type = object({
    enabled                      = optional(bool, false)
    cluster_id                   = optional(string)
    kubernetes_version           = optional(string)
    image_id                     = optional(string)
    shape                        = optional(string, "VM.Standard.E5.Flex")
    ocpus                        = optional(number, 8)
    memory_gbs                   = optional(number, 64)
    node_count                   = optional(number, 1)
    boot_volume_size_gb          = optional(number, 100)
    subnet_id                    = optional(string)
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
    condition     = !var.oke.enabled || (var.oke.cluster_id != null && var.oke.kubernetes_version != null && var.oke.image_id != null)
    error_message = "oke.cluster_id, oke.kubernetes_version and oke.image_id (an OKE node image for the shape) are required when oke.enabled is true."
  }
}
