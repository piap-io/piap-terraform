variable "node_name" {
  description = "Name shown in My computers (PIAP_NAME)."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9][A-Za-z0-9._-]{0,62}$", var.node_name))
    error_message = "node_name must be 1-63 characters: letters, digits, dot, underscore or hyphen."
  }
}

variable "variant" {
  description = "Image variant: cpu or cuda (NVIDIA GPU)."
  type        = string
  default     = "cpu"

  validation {
    condition     = contains(["cpu", "cuda"], var.variant)
    error_message = "variant must be cpu or cuda."
  }
}

variable "image_repository" {
  description = "Official piap node image repository."
  type        = string
  default     = "registry.piap.io/piap/node"
}

variable "image_version" {
  description = "Pinned image version (for example 0.1.0). The tag becomes <version>-<variant>. Empty string uses the floating tag (cpu or cuda)."
  type        = string
  default     = "0.1.0"
}

variable "node_env" {
  description = "Additional non-secret environment variables documented for the container (PIAP_NETWORK, PIAP_MODELS, PIAP_MAX_MEMORY_PERCENT, TZ, HTTPS_PROXY, ...). The token is never passed here."
  type        = map(string)
  default     = {}

  validation {
    condition     = length(setintersection(keys(var.node_env), ["PIAP_TOKEN", "PIAP_TOKEN_FILE", "PIAP_NAME", "PIAP_DATA_DIR"])) == 0
    error_message = "node_env must not set PIAP_TOKEN, PIAP_TOKEN_FILE, PIAP_NAME or PIAP_DATA_DIR; the module manages them."
  }

  validation {
    condition     = alltrue([for k, v in var.node_env : can(regex("^[A-Za-z_][A-Za-z0-9_]*$", k)) && !can(regex("[\r\n]", v))])
    error_message = "node_env keys must be valid variable names and values must be single-line."
  }
}

variable "token_fetch_script" {
  description = "Bash snippet that prints the server token to stdout. It runs as root on every service start, so rotating the secret and restarting the service picks up the new token."
  type        = string
}

variable "install_nvidia_driver" {
  description = "With variant cuda, install the NVIDIA driver with ubuntu-drivers when nvidia-smi is not available (then reboot once)."
  type        = bool
  default     = true
}

variable "nvidia_driver_branch" {
  description = "NVIDIA server driver branch installed by ubuntu-drivers. The docs require driver 531 or later."
  type        = string
  default     = "570"

  validation {
    condition     = can(regex("^[0-9]{3}$", var.nvidia_driver_branch)) && tonumber(var.nvidia_driver_branch) >= 531
    error_message = "nvidia_driver_branch must be a three digit branch, 531 or later."
  }
}

variable "publish_metrics_port" {
  description = "Publish the health, status and metrics port 9090 on 127.0.0.1 of the host only."
  type        = bool
  default     = true
}
