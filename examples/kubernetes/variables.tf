variable "piap_token" {
  description = "Server token with the pull and computers scopes. Pass it with TF_VAR_piap_token, never in a committed file."
  type        = string
  sensitive   = true
}

variable "kubeconfig" {
  description = "Path to the kubeconfig of your cluster (any cloud or on-premise)."
  type        = string
  default     = "~/.kube/config"
}

variable "kube_context" {
  description = "Context inside the kubeconfig. Null uses the current context."
  type        = string
  default     = null
}

variable "gpu" {
  description = "Run on NVIDIA GPU nodes (cuda variant)."
  type        = bool
  default     = false
}

variable "replicas" {
  description = "Number of computers (pods)."
  type        = number
  default     = 1
}

variable "storage_class" {
  description = "StorageClass for /data. Null uses the cluster default."
  type        = string
  default     = null
}
