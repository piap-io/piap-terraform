data "oci_identity_availability_domains" "this" {
  compartment_id = var.tenancy_ocid
}

data "oci_core_subnet" "this" {
  subnet_id = var.subnet_id
}

data "oci_core_images" "ubuntu" {
  count = local.vms_enabled && var.image_id == null ? 1 : 0

  compartment_id           = var.compartment_id
  operating_system         = "Canonical Ubuntu"
  operating_system_version = "24.04"
  shape                    = var.shape
  sort_by                  = "TIMECREATED"
  sort_order               = "DESC"

  filter {
    name   = "display_name"
    values = [var.architecture == "arm64" ? "^Canonical-Ubuntu-24\\.04-aarch64-.*" : "^Canonical-Ubuntu-24\\.04-[0-9].*"]
    regex  = true
  }
}

resource "random_string" "suffix" {
  length  = 6
  upper   = false
  special = false
}

# Token in OCI Vault; the instances read it with their instance principal at every start.
resource "oci_vault_secret" "token" {
  count = local.vms_enabled ? 1 : 0

  compartment_id = var.compartment_id
  vault_id       = var.vault_id
  key_id         = var.kms_key_id
  secret_name    = "${var.name}-token-${random_string.suffix.result}"
  description    = "piap server token for ${var.name}"
  freeform_tags  = local.freeform_tags

  secret_content {
    content_type = "BASE64"
    content      = base64encode(var.piap_token)
  }

  lifecycle {
    precondition {
      condition     = var.vault_id != null && var.kms_key_id != null
      error_message = "vault_id and kms_key_id are required to store the token when instance_count > 0."
    }
  }
}

resource "oci_identity_dynamic_group" "vm" {
  count = local.vms_enabled && var.create_iam ? 1 : 0

  compartment_id = var.tenancy_ocid
  name           = "${var.name}-vm-${random_string.suffix.result}"
  description    = "piap node instances (${var.name})"
  matching_rule  = "ANY {${join(", ", [for i in oci_core_instance.vm : "instance.id = '${i.id}'"])}}"
  freeform_tags  = local.freeform_tags
}

resource "oci_identity_policy" "read_token" {
  count = local.vms_enabled && var.create_iam ? 1 : 0

  compartment_id = var.compartment_id
  name           = "${var.name}-read-token-${random_string.suffix.result}"
  description    = "Lets the piap node instances read their token secret"
  statements = [
    "Allow dynamic-group ${oci_identity_dynamic_group.vm[0].name} to read secret-bundles in compartment id ${var.compartment_id} where target.secret.id = '${oci_vault_secret.token[0].id}'",
  ]
  freeform_tags = local.freeform_tags
}

# Network security group with a single egress rule (TCP 443) and no ingress rule.
resource "oci_core_network_security_group" "vm" {
  count = local.vms_enabled ? 1 : 0

  compartment_id = var.compartment_id
  vcn_id         = data.oci_core_subnet.this.vcn_id
  display_name   = "${var.name}-nsg"
  freeform_tags  = local.freeform_tags
}

resource "oci_core_network_security_group_security_rule" "egress_https" {
  count = local.vms_enabled ? 1 : 0

  network_security_group_id = oci_core_network_security_group.vm[0].id
  direction                 = "EGRESS"
  protocol                  = "6"
  destination               = "0.0.0.0/0"
  destination_type          = "CIDR_BLOCK"
  description               = "HTTPS to the piap hosts and OS packages"

  tcp_options {
    destination_port_range {
      min = 443
      max = 443
    }
  }
}

module "cloud_init" {
  source = "../node-cloud-init"
  count  = var.instance_count

  node_name             = local.node_names[count.index]
  variant               = local.variant
  image_version         = var.image_version
  node_env              = var.node_env
  token_fetch_script    = local.token_fetch_script
  install_nvidia_driver = var.install_nvidia_driver
  nvidia_driver_branch  = var.nvidia_driver_branch
  publish_metrics_port  = var.publish_metrics_port
}

resource "oci_core_instance" "vm" {
  count = var.instance_count

  compartment_id      = var.compartment_id
  availability_domain = data.oci_identity_availability_domains.this.availability_domains[var.availability_domain_numbers[count.index % length(var.availability_domain_numbers)] - 1].name
  display_name        = local.node_names[count.index]
  shape               = var.shape
  freeform_tags       = merge(local.freeform_tags, { variant = local.variant })

  dynamic "shape_config" {
    for_each = local.flex ? [1] : []
    content {
      ocpus         = var.shape_ocpus
      memory_in_gbs = var.shape_memory_gbs
    }
  }

  source_details {
    source_type             = "image"
    source_id               = coalesce(var.image_id, try(data.oci_core_images.ubuntu[0].images[0].id, null))
    boot_volume_size_in_gbs = var.root_disk_size_gb
  }

  create_vnic_details {
    subnet_id        = var.subnet_id
    assign_public_ip = var.assign_public_ip
    nsg_ids          = [oci_core_network_security_group.vm[0].id]
    display_name     = "${local.node_names[count.index]}-vnic"
  }

  metadata = merge(
    { user_data = module.cloud_init[count.index].user_data_base64 },
    var.ssh_authorized_keys == null ? {} : { ssh_authorized_keys = var.ssh_authorized_keys }
  )

  depends_on = [oci_vault_secret.token]

  lifecycle {
    ignore_changes = [source_details[0].source_id]
  }
}
