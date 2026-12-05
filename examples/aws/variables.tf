variable "region" {
  description = "AWS region."
  type        = string
  default     = "us-east-1"
}

variable "piap_token" {
  description = "Server token with the pull and computers scopes. Pass it with TF_VAR_piap_token, never in a committed file."
  type        = string
  sensitive   = true
}

variable "gpu" {
  description = "Use an NVIDIA GPU instance and the cuda variant."
  type        = bool
  default     = false
}

variable "instance_type" {
  description = "EC2 instance type (for example m6i.xlarge for cpu, g5.xlarge for cuda)."
  type        = string
  default     = "m6i.xlarge"
}

variable "instance_count" {
  description = "Number of VMs."
  type        = number
  default     = 1
}

variable "subnet_ids" {
  description = "Subnets for the VMs. Null uses the default VPC subnets with a public IP (egress only)."
  type        = list(string)
  default     = null
}

variable "eks_cluster_name" {
  description = "Existing EKS cluster for an optional node group and the Helm chart. Null skips Kubernetes."
  type        = string
  default     = null
}
