variable "subscription_id" {
  description = "Azure subscription ID."
  type        = string
}

variable "location" {
  description = "Azure region."
  type        = string
  default     = "eastus2"
}

variable "piap_token" {
  description = "Server token with the pull and computers scopes. Pass it with TF_VAR_piap_token."
  type        = string
  sensitive   = true
}

variable "gpu" {
  description = "Use an N-series NVIDIA size and the cuda variant."
  type        = bool
  default     = false
}

variable "vm_size" {
  description = "VM size (Standard_D4s_v5 for cpu, Standard_NC4as_T4_v3 for cuda)."
  type        = string
  default     = "Standard_D4s_v5"
}

variable "instance_count" {
  description = "Number of VMs."
  type        = number
  default     = 1
}

variable "admin_ssh_public_key" {
  description = "SSH public key for the admin user (required by Azure; no inbound rule is created)."
  type        = string
}

variable "aks_cluster_name" {
  description = "Existing AKS cluster for an optional node pool and the Helm chart. Null skips Kubernetes."
  type        = string
  default     = null
}

variable "aks_resource_group_name" {
  description = "Resource group of the AKS cluster."
  type        = string
  default     = null
}
