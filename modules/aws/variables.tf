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
  description = "AWS region for every regional resource. Null uses the provider region."
  type        = string
  default     = null
}

variable "instance_type" {
  description = "EC2 instance type. Use a GPU type (g4dn, g5, g6, ...) with gpu = true, or a Graviton type with architecture = arm64."
  type        = string
  default     = "m6i.xlarge"
}

variable "subnet_ids" {
  description = "Subnets for the instances (round robin). Private subnets need a NAT gateway or an egress proxy towards the piap hosts."
  type        = list(string)

  validation {
    condition     = length(var.subnet_ids) > 0
    error_message = "subnet_ids must contain at least one subnet."
  }
}

variable "associate_public_ip" {
  description = "Associate a public IP (egress only; no inbound rule is ever created)."
  type        = bool
  default     = false
}

variable "ami_id" {
  description = "AMI override. Null uses the latest Canonical Ubuntu 24.04 LTS for the architecture."
  type        = string
  default     = null
}

variable "key_name" {
  description = "Optional EC2 key pair. No inbound rule is created, so SSH access needs your own path (for example SSM)."
  type        = string
  default     = null
}

variable "secret_recovery_window_days" {
  description = "Recovery window of the Secrets Manager secret (0 deletes it immediately)."
  type        = number
  default     = 7
}

variable "aws_cli_image" {
  description = "Container image used on the VM to read the token from Secrets Manager with the instance role."
  type        = string
  default     = "public.ecr.aws/aws-cli/aws-cli:2.43.3"
}

variable "tags" {
  description = "Tags added to every resource."
  type        = map(string)
  default     = {}
}

variable "eks" {
  description = "Optional EKS managed node group in an existing cluster, plus the official piap Helm chart (requires the helm and kubernetes providers configured for the cluster)."
  type = object({
    enabled                      = optional(bool, false)
    cluster_name                 = optional(string)
    subnet_ids                   = optional(list(string))
    instance_types               = optional(list(string), ["m6i.2xlarge"])
    capacity_type                = optional(string, "ON_DEMAND")
    node_count                   = optional(number, 1)
    disk_size_gb                 = optional(number, 100)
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
    condition     = !var.eks.enabled || var.eks.cluster_name != null
    error_message = "eks.cluster_name is required when eks.enabled is true."
  }

  validation {
    condition     = contains(["ON_DEMAND", "SPOT"], var.eks.capacity_type)
    error_message = "eks.capacity_type must be ON_DEMAND or SPOT."
  }
}
