provider "google" {
  project = var.project_id
  region  = var.region
}

data "google_client_config" "current" {}

data "google_container_cluster" "this" {
  count    = var.gke_cluster == null ? 0 : 1
  name     = var.gke_cluster
  location = var.gke_location
}

locals {
  k8s_host = try("https://${data.google_container_cluster.this[0].endpoint}", null)
  k8s_ca   = try(base64decode(data.google_container_cluster.this[0].master_auth[0].cluster_ca_certificate), null)
}

provider "kubernetes" {
  host                   = local.k8s_host
  cluster_ca_certificate = local.k8s_ca
  token                  = data.google_client_config.current.access_token
}

provider "helm" {
  kubernetes = {
    host                   = local.k8s_host
    cluster_ca_certificate = local.k8s_ca
    token                  = data.google_client_config.current.access_token
  }
}

# Dedicated network with Cloud NAT: the VMs have no public IP and only egress.
resource "google_compute_network" "this" {
  name                    = "piap-node"
  auto_create_subnetworks = false
}

resource "google_compute_subnetwork" "this" {
  name                     = "piap-node"
  network                  = google_compute_network.this.id
  region                   = var.region
  ip_cidr_range            = "10.42.0.0/24"
  private_ip_google_access = true
}

resource "google_compute_router" "this" {
  name    = "piap-node"
  network = google_compute_network.this.id
  region  = var.region
}

resource "google_compute_router_nat" "this" {
  name                               = "piap-node"
  router                             = google_compute_router.this.name
  region                             = var.region
  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "ALL_SUBNETWORKS_ALL_IP_RANGES"
}

module "piap_node" {
  source = "../../modules/gcp"

  name           = "piap-node"
  project_id     = var.project_id
  region         = var.region
  zone           = var.zone
  piap_token     = var.piap_token
  gpu            = var.gpu
  machine_type   = var.machine_type
  gpu_type       = var.gpu_type
  instance_count = var.instance_count
  network        = google_compute_network.this.self_link
  subnetwork     = google_compute_subnetwork.this.self_link

  node_env = {
    PIAP_MAX_MEMORY_PERCENT = "70"
    PIAP_DISK_GB            = "40"
  }

  gke = {
    enabled      = var.gke_cluster != null
    cluster      = var.gke_cluster
    location     = var.gke_location
    machine_type = var.gpu ? "g2-standard-8" : "n2-standard-8"
  }

  depends_on = [google_compute_router_nat.this]
}
