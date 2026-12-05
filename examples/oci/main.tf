provider "oci" {
  region = var.region
}

data "oci_containerengine_cluster_kube_config" "this" {
  count      = var.oke_cluster_id == null ? 0 : 1
  cluster_id = var.oke_cluster_id
}

locals {
  kubeconfig = try(yamldecode(data.oci_containerengine_cluster_kube_config.this[0].content), null)
  k8s_host   = try(local.kubeconfig.clusters[0].cluster.server, null)
  k8s_ca     = try(base64decode(local.kubeconfig.clusters[0].cluster["certificate-authority-data"]), null)
  k8s_exec_args = [
    "ce", "cluster", "generate-token", "--cluster-id", coalesce(var.oke_cluster_id, "none"), "--region", var.region,
  ]
}

provider "kubernetes" {
  host                   = local.k8s_host
  cluster_ca_certificate = local.k8s_ca

  exec {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "oci"
    args        = local.k8s_exec_args
  }
}

provider "helm" {
  kubernetes = {
    host                   = local.k8s_host
    cluster_ca_certificate = local.k8s_ca
    exec = {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "oci"
      args        = local.k8s_exec_args
    }
  }
}

# Dedicated VCN: private subnet, NAT gateway, security list without ingress rules.
resource "oci_core_vcn" "this" {
  compartment_id = var.compartment_id
  cidr_blocks    = ["10.42.0.0/24"]
  display_name   = "piap-node"
  dns_label      = "piapnode"
}

resource "oci_core_nat_gateway" "this" {
  compartment_id = var.compartment_id
  vcn_id         = oci_core_vcn.this.id
  display_name   = "piap-node"
}

resource "oci_core_route_table" "private" {
  compartment_id = var.compartment_id
  vcn_id         = oci_core_vcn.this.id
  display_name   = "piap-node-private"

  route_rules {
    destination       = "0.0.0.0/0"
    destination_type  = "CIDR_BLOCK"
    network_entity_id = oci_core_nat_gateway.this.id
  }
}

resource "oci_core_security_list" "private" {
  compartment_id = var.compartment_id
  vcn_id         = oci_core_vcn.this.id
  display_name   = "piap-node-egress-https"

  egress_security_rules {
    destination = "0.0.0.0/0"
    protocol    = "6"

    tcp_options {
      min = 443
      max = 443
    }
  }
}

resource "oci_core_subnet" "private" {
  compartment_id             = var.compartment_id
  vcn_id                     = oci_core_vcn.this.id
  cidr_block                 = "10.42.0.0/26"
  display_name               = "piap-node-private"
  dns_label                  = "nodes"
  prohibit_public_ip_on_vnic = true
  route_table_id             = oci_core_route_table.private.id
  security_list_ids          = [oci_core_security_list.private.id]
}

module "piap_node" {
  source = "../../modules/oci"

  name           = "piap-node"
  region         = var.region
  tenancy_ocid   = var.tenancy_ocid
  compartment_id = var.compartment_id
  subnet_id      = oci_core_subnet.private.id
  vault_id       = var.vault_id
  kms_key_id     = var.kms_key_id
  piap_token     = var.piap_token
  gpu            = var.gpu
  shape          = var.shape
  instance_count = var.instance_count

  node_env = {
    PIAP_MAX_MEMORY_PERCENT = "70"
    PIAP_DISK_GB            = "40"
  }

  oke = {
    enabled            = var.oke_cluster_id != null
    cluster_id         = var.oke_cluster_id
    kubernetes_version = var.oke_kubernetes_version
    image_id           = var.oke_image_id
    shape              = var.gpu ? "VM.GPU.A10.1" : "VM.Standard.E5.Flex"
  }
}
