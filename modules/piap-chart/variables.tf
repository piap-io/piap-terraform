variable "piap_token" {
  description = "Server token (piap_st_...) with the pull and computers scopes. Stored only in Kubernetes Secrets, never in the Helm release values."
  type        = string
  sensitive   = true

  validation {
    condition     = startswith(var.piap_token, "piap_st_")
    error_message = "piap_token must be a server token starting with piap_st_."
  }
}

variable "namespace" {
  description = "Namespace for the release."
  type        = string
  default     = "piap"
}

variable "create_namespace" {
  description = "Create the namespace (with the restricted Pod Security level)."
  type        = bool
  default     = true
}

variable "release_name" {
  description = "Helm release name."
  type        = string
  default     = "piap-node"
}

variable "chart_version" {
  description = "Version of oci://registry.piap.io/piap/charts/node. The chart has the same version as the image."
  type        = string
  default     = "0.1.0"
}

variable "variant" {
  description = "Image variant (image.variant): cpu or cuda."
  type        = string
  default     = "cpu"

  validation {
    condition     = contains(["cpu", "cuda"], var.variant)
    error_message = "variant must be cpu or cuda."
  }
}

variable "replicas" {
  description = "Number of computers (pods)."
  type        = number
  default     = 1

  validation {
    condition     = var.replicas >= 0 && floor(var.replicas) == var.replicas
    error_message = "replicas must be a whole number, 0 or more."
  }
}

variable "network" {
  description = "piap network: prod or lab."
  type        = string
  default     = "prod"

  validation {
    condition     = contains(["prod", "lab"], var.network)
    error_message = "network must be prod or lab."
  }
}

variable "gpu_count" {
  description = "GPUs per pod (gpu.count) when variant is cuda."
  type        = number
  default     = 1
}

variable "persistence_size" {
  description = "Size of the /data volume per pod (60Gi or more)."
  type        = string
  default     = "60Gi"
}

variable "storage_class" {
  description = "StorageClass for /data. Null uses the cluster default."
  type        = string
  default     = null
}

variable "node_selector" {
  description = "Node selector for the pods."
  type        = map(string)
  default     = {}
}

variable "tolerations" {
  description = "Tolerations for the pods. With cuda, the nvidia.com/gpu toleration is always added."
  type = list(object({
    key      = string
    operator = optional(string, "Exists")
    value    = optional(string)
    effect   = optional(string, "NoSchedule")
  }))
  default = []
}

variable "network_policy" {
  description = "Create the chart NetworkPolicy (egress only to 443 and DNS)."
  type        = bool
  default     = true
}

variable "service_monitor" {
  description = "Create a ServiceMonitor (requires Prometheus Operator CRDs)."
  type        = bool
  default     = false
}

variable "extra_values" {
  description = "Additional values files (YAML strings) merged after the module values, for example the policy.* values of the chart."
  type        = list(string)
  default     = []
}

variable "wait" {
  description = "Wait for the pods to be ready."
  type        = bool
  default     = true
}

variable "timeout" {
  description = "Helm timeout in seconds."
  type        = number
  default     = 900
}

variable "install_nvidia_device_plugin" {
  description = "Install the NVIDIA device plugin chart (only when variant is cuda). Disable it when your provider installs it (GKE, OKE) or you already run the GPU Operator."
  type        = bool
  default     = false
}

variable "nvidia_device_plugin_version" {
  description = "Version of the nvidia-device-plugin chart."
  type        = string
  default     = "0.17.4"
}
