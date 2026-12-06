variable "piap_token" {
  description = "Server token (piap_st_...) with the pull and computers scopes. Stored only in Kubernetes Secrets."
  type        = string
  sensitive   = true
}

variable "name" {
  description = "Prefix of the computer names; each pod shows up in My computers as <name>-<pod>. Empty uses the pod name."
  type        = string
  default     = ""
}

variable "namespace" {
  description = "Namespace for piap."
  type        = string
  default     = "piap"
}

variable "create_namespace" {
  description = "Create the namespace (with the restricted Pod Security level). Set false if it already exists."
  type        = bool
  default     = true
}

variable "release_name" {
  description = "Helm release name."
  type        = string
  default     = "piap-node"
}

variable "gpu" {
  description = "Run on NVIDIA GPUs (variant cuda)."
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
  description = "Version of the node chart and image (the chart has the same version as the image)."
  type        = string
  default     = "0.1.0"

  validation {
    condition     = can(regex("^[0-9]+\\.[0-9]+\\.[0-9]+", var.image_version))
    error_message = "image_version must be a version such as 0.1.0."
  }
}

variable "replicas" {
  description = "Number of computers (pods)."
  type        = number
  default     = 1
}

variable "gpu_count" {
  description = "GPUs per pod when gpu is true."
  type        = number
  default     = 1
}

variable "storage_class" {
  description = "StorageClass for the /data volume. Null uses the cluster default (on-premise: local-path, Longhorn, Ceph, ...)."
  type        = string
  default     = null
}

variable "persistence_size" {
  description = "Size of the /data volume per pod (60Gi or more)."
  type        = string
  default     = "60Gi"
}

variable "node_selector" {
  description = "Node selector, for example the labels of your GPU node pool."
  type        = map(string)
  default     = {}
}

variable "tolerations" {
  description = "Tolerations for the pods. With GPU, the nvidia.com/gpu toleration is always added."
  type = list(object({
    key      = string
    operator = optional(string, "Exists")
    value    = optional(string)
    effect   = optional(string, "NoSchedule")
  }))
  default = []
}

variable "node_env" {
  description = "Documented container settings with the same names as in Docker (PIAP_MAX_MEMORY_PERCENT, PIAP_DISK_GB, PIAP_HOURS, PIAP_DAYS, TZ, PIAP_MODELS, PIAP_NETWORKS, PIAP_NETWORK, HTTPS_PROXY, ...). The module turns them into the chart values."
  type        = map(string)
  default     = {}

  validation {
    condition     = length(setintersection(keys(var.node_env), ["PIAP_TOKEN", "PIAP_TOKEN_FILE", "PIAP_NAME", "PIAP_DATA_DIR", "PIAP_LISTEN"])) == 0
    error_message = "node_env must not set PIAP_TOKEN, PIAP_TOKEN_FILE, PIAP_NAME, PIAP_DATA_DIR or PIAP_LISTEN; the chart manages them (use name for PIAP_NAME)."
  }
}

variable "install_nvidia_device_plugin" {
  description = "Install the NVIDIA device plugin (only with gpu). Leave false when your provider or the GPU Operator already installs it (GKE, OKE, most managed GPU pools)."
  type        = bool
  default     = false
}

variable "network_policy" {
  description = "Create the chart NetworkPolicy (egress only to 443 and DNS)."
  type        = bool
  default     = true
}

variable "service_monitor" {
  description = "Create a ServiceMonitor (requires the Prometheus Operator CRDs)."
  type        = bool
  default     = false
}

variable "extra_values" {
  description = "Additional chart values files (YAML strings), merged last."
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
