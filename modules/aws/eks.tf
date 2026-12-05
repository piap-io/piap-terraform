locals {
  eks_enabled = var.eks.enabled

  eks_ami_type = {
    "cpu-amd64"  = "AL2023_x86_64_STANDARD"
    "cpu-arm64"  = "AL2023_ARM_64_STANDARD"
    "cuda-amd64" = "AL2023_x86_64_NVIDIA"
    "cuda-arm64" = "AL2023_ARM_64_NVIDIA"
  }["${local.variant}-${var.architecture}"]

  eks_pool_label = { "piap-node/pool" = var.name }

  eks_dedicated_toleration = [{
    key      = "piap-node/dedicated"
    operator = "Equal"
    value    = "true"
    effect   = "NoSchedule"
  }]
}

data "aws_iam_policy_document" "eks_node_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "eks_node" {
  count = local.eks_enabled ? 1 : 0

  name_prefix        = "${var.name}-eks-"
  assume_role_policy = data.aws_iam_policy_document.eks_node_assume.json
  tags               = local.tags
}

resource "aws_iam_role_policy_attachment" "eks_node" {
  for_each = local.eks_enabled ? toset([
    "AmazonEKSWorkerNodePolicy",
    "AmazonEKS_CNI_Policy",
    "AmazonEC2ContainerRegistryReadOnly",
  ]) : toset([])

  role       = aws_iam_role.eks_node[0].name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/${each.value}"
}

resource "aws_eks_node_group" "this" {
  count = local.eks_enabled ? 1 : 0

  region          = var.region
  cluster_name    = var.eks.cluster_name
  node_group_name = "${var.name}-${local.variant}"
  node_role_arn   = aws_iam_role.eks_node[0].arn
  subnet_ids      = var.eks.subnet_ids != null ? var.eks.subnet_ids : var.subnet_ids
  ami_type        = local.eks_ami_type
  capacity_type   = var.eks.capacity_type
  instance_types  = var.eks.instance_types
  disk_size       = var.eks.disk_size_gb

  scaling_config {
    desired_size = var.eks.node_count
    min_size     = var.eks.node_count
    max_size     = var.eks.node_count
  }

  update_config {
    max_unavailable = 1
  }

  labels = merge(local.eks_pool_label, local.gpu ? { "nvidia.com/gpu.present" = "true" } : {})

  dynamic "taint" {
    for_each = var.eks.dedicated ? [1] : []
    content {
      key    = "piap-node/dedicated"
      value  = "true"
      effect = "NO_SCHEDULE"
    }
  }

  tags = local.tags

  depends_on = [aws_iam_role_policy_attachment.eks_node]
}

module "chart" {
  source = "../piap-chart"
  count  = local.eks_enabled && var.eks.install_chart ? 1 : 0

  piap_token                   = var.piap_token
  chart_version                = var.image_version == "" ? "0.1.0" : var.image_version
  variant                      = local.variant
  network                      = local.network
  namespace                    = var.eks.namespace
  replicas                     = var.eks.replicas
  storage_class                = var.eks.storage_class
  persistence_size             = var.eks.persistence_size
  network_policy               = var.eks.network_policy
  node_selector                = local.eks_pool_label
  tolerations                  = var.eks.dedicated ? local.eks_dedicated_toleration : []
  install_nvidia_device_plugin = var.eks.install_nvidia_device_plugin
  extra_values                 = var.eks.extra_values

  depends_on = [aws_eks_node_group.this]
}
