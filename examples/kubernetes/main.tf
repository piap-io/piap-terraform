# piap on a Kubernetes cluster that already exists (EKS, GKE, AKS, OKE, k3s,
# on-premise, ...). No nodes are created: the pods run on your current nodes.
provider "kubernetes" {
  config_path    = var.kubeconfig
  config_context = var.kube_context
}

provider "helm" {
  kubernetes = {
    config_path    = var.kubeconfig
    config_context = var.kube_context
  }
}

module "piap_node" {
  source = "../../modules/kubernetes"

  name          = "k8s"
  piap_token    = var.piap_token
  gpu           = var.gpu
  replicas      = var.replicas
  storage_class = var.storage_class

  node_env = {
    PIAP_MAX_MEMORY_PERCENT = "70"
    PIAP_DISK_GB            = "40"
  }
}
