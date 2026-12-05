variable "project_id" {
  description = "Google Cloud project ID."
  type        = string
}

variable "region" {
  description = "Region."
  type        = string
  default     = "us-central1"
}

variable "zone" {
  description = "Zone for the VMs."
  type        = string
  default     = "us-central1-a"
}

variable "piap_token" {
  description = "Server token with the pull and computers scopes. Pass it with TF_VAR_piap_token."
  type        = string
  sensitive   = true
}

variable "gpu" {
  description = "Attach an NVIDIA GPU and use the cuda variant."
  type        = bool
  default     = false
}

variable "machine_type" {
  description = "Machine type (n2-standard-4 for cpu, g2-standard-8 with a built-in L4, or n1-standard-8 plus gpu_type)."
  type        = string
  default     = "n2-standard-4"
}

variable "gpu_type" {
  description = "Accelerator to attach (for example nvidia-tesla-t4). Null for machine types with built-in GPUs."
  type        = string
  default     = null
}

variable "instance_count" {
  description = "Number of VMs."
  type        = number
  default     = 1
}

variable "gke_cluster" {
  description = "Existing GKE cluster name for an optional node pool and the Helm chart. Null skips Kubernetes."
  type        = string
  default     = null
}

variable "gke_location" {
  description = "Location (region or zone) of the GKE cluster."
  type        = string
  default     = null
}
