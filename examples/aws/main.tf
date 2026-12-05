provider "aws" {
  region = var.region

  default_tags {
    tags = {
      project = "piap-node-example"
    }
  }
}

data "aws_eks_cluster" "this" {
  count = var.eks_cluster_name == null ? 0 : 1
  name  = var.eks_cluster_name
}

locals {
  k8s_host = try(data.aws_eks_cluster.this[0].endpoint, null)
  k8s_ca   = try(base64decode(data.aws_eks_cluster.this[0].certificate_authority[0].data), null)
  k8s_exec_args = [
    "eks", "get-token", "--cluster-name", coalesce(var.eks_cluster_name, "none"), "--region", var.region,
  ]
}

provider "kubernetes" {
  host                   = local.k8s_host
  cluster_ca_certificate = local.k8s_ca

  exec {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args        = local.k8s_exec_args
  }
}

provider "helm" {
  kubernetes = {
    host                   = local.k8s_host
    cluster_ca_certificate = local.k8s_ca
    exec = {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = local.k8s_exec_args
    }
  }
}

data "aws_vpc" "default" {
  count   = var.subnet_ids == null ? 1 : 0
  default = true
}

data "aws_subnets" "default" {
  count = var.subnet_ids == null ? 1 : 0

  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default[0].id]
  }
}

module "piap_node" {
  source = "../../modules/aws"

  name                = "piap-node"
  piap_token          = var.piap_token
  gpu                 = var.gpu
  instance_type       = var.instance_type
  instance_count      = var.instance_count
  subnet_ids          = var.subnet_ids != null ? var.subnet_ids : data.aws_subnets.default[0].ids
  associate_public_ip = var.subnet_ids == null

  node_env = {
    PIAP_MAX_MEMORY_PERCENT = "70"
    PIAP_DISK_GB            = "40"
  }

  eks = {
    enabled        = var.eks_cluster_name != null
    cluster_name   = var.eks_cluster_name
    instance_types = [var.gpu ? "g5.2xlarge" : "m6i.2xlarge"]
    storage_class  = "gp3"
  }
}
