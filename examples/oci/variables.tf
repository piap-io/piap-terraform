variable "region" {
  description = "OCI region (for example us-ashburn-1)."
  type        = string
}

variable "tenancy_ocid" {
  description = "Tenancy OCID."
  type        = string
}

variable "compartment_id" {
  description = "Compartment OCID for every resource."
  type        = string
}

variable "vault_id" {
  description = "Existing OCI Vault for the token secret."
  type        = string
}

variable "kms_key_id" {
  description = "Master encryption key in that Vault."
  type        = string
}

variable "piap_token" {
  description = "Server token with the pull and computers scopes. Pass it with TF_VAR_piap_token."
  type        = string
  sensitive   = true
}

variable "gpu" {
  description = "Use a GPU shape and the cuda variant."
  type        = bool
  default     = false
}

variable "shape" {
  description = "Compute shape (VM.Standard.E5.Flex for cpu, VM.GPU.A10.1 for cuda)."
  type        = string
  default     = "VM.Standard.E5.Flex"
}

variable "instance_count" {
  description = "Number of instances."
  type        = number
  default     = 1
}

variable "oke_cluster_id" {
  description = "Existing OKE cluster for an optional node pool and the Helm chart. Null skips Kubernetes."
  type        = string
  default     = null
}

variable "oke_kubernetes_version" {
  description = "Kubernetes version of the OKE node pool (for example v1.33.1)."
  type        = string
  default     = null
}

variable "oke_image_id" {
  description = "OKE node image for the node pool shape (see oci ce node-pool-options get)."
  type        = string
  default     = null
}
