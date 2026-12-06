variable "piap_token" {
  description = "Server token (piap_st_...) with the pull and computers scopes. Uploaded over SSH to a root-only file; never in outputs or logs."
  type        = string
  sensitive   = true

  validation {
    condition     = startswith(var.piap_token, "piap_st_")
    error_message = "piap_token must be a server token starting with piap_st_."
  }
}

variable "name" {
  description = "Prefix of the computer names: hosts without their own name become <name>-0, <name>-1, ..."
  type        = string
  default     = "piap-node"
}

variable "hosts" {
  description = "Existing Linux machines (any cloud or on-premise) reachable over SSH. Give each one a name so it stays stable if you reorder the list."
  type = list(object({
    host = string
    name = optional(string)
    user = optional(string)
    port = optional(number)
  }))

  validation {
    condition     = length(var.hosts) == length(distinct([for i, h in var.hosts : coalesce(h.name, "#${i}")]))
    error_message = "Host names must be unique."
  }
}

variable "ssh_user" {
  description = "SSH user for hosts without their own user. It must be root or have passwordless sudo."
  type        = string
  default     = "root"
}

variable "ssh_private_key" {
  description = "SSH private key (contents, not a path; use file(\"~/.ssh/id_ed25519\")). Null uses the SSH agent."
  type        = string
  default     = null
  sensitive   = true
}

variable "bastion" {
  description = "Optional jump host to reach the machines. Uses ssh_private_key (or the agent) when private_key is not set."
  type = object({
    host = string
    user = optional(string)
    port = optional(number, 22)
  })
  default = null
}

variable "bastion_private_key" {
  description = "SSH private key for the bastion when it differs from ssh_private_key."
  type        = string
  default     = null
  sensitive   = true
}

variable "gpu" {
  description = "Use the NVIDIA GPU (variant cuda). The NVIDIA driver 531 or later must already be installed; the module installs NVIDIA Container Toolkit."
  type        = bool
  default     = false
}

variable "variant" {
  description = "Image variant: cpu or cuda. Null picks it from gpu."
  type        = string
  default     = null

  validation {
    condition     = var.variant == null || contains(["cpu", "cuda"], coalesce(var.variant, "cpu"))
    error_message = "variant must be cpu or cuda."
  }
}

variable "image_version" {
  description = "Pinned image version (the tag is <version>-<variant>). Empty uses the floating tag."
  type        = string
  default     = "0.1.0"
}

variable "node_env" {
  description = "Documented container settings (PIAP_NETWORK, PIAP_MAX_MEMORY_PERCENT, PIAP_DISK_GB, PIAP_HOURS, PIAP_DAYS, TZ, HTTPS_PROXY, ...). The module manages PIAP_TOKEN_FILE and PIAP_NAME."
  type        = map(string)
  default     = {}
}

variable "publish_metrics_port" {
  description = "Publish the health, status and metrics port 9090 on 127.0.0.1 of each host only."
  type        = bool
  default     = true
}
