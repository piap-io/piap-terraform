variable "piap_token" {
  description = "Server token with the pull and computers scopes. Pass it with TF_VAR_piap_token, never in a committed file."
  type        = string
  sensitive   = true
}

variable "hosts" {
  description = "Existing machines reachable over SSH (any cloud or on-premise)."
  type = list(object({
    host = string
    name = optional(string)
    user = optional(string)
    port = optional(number)
  }))
}

variable "ssh_user" {
  description = "SSH user (root or with passwordless sudo)."
  type        = string
  default     = "ubuntu"
}

variable "ssh_private_key_file" {
  description = "Path to the SSH private key. Null uses the SSH agent."
  type        = string
  default     = null
}

variable "gpu" {
  description = "Use the NVIDIA GPU (the driver must already be installed)."
  type        = bool
  default     = false
}
