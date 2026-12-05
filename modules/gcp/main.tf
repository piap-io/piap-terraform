data "google_compute_image" "ubuntu" {
  count = local.vms_enabled ? 1 : 0

  project = "ubuntu-os-cloud"
  family  = "ubuntu-2404-lts-${var.architecture}"
}

# Token in Secret Manager; the VMs read it with their service account at every start.
resource "google_secret_manager_secret" "token" {
  count = local.vms_enabled ? 1 : 0

  project   = var.project_id
  secret_id = "${var.name}-token"
  labels    = local.labels

  replication {
    user_managed {
      replicas {
        location = var.region
      }
    }
  }
}

resource "google_secret_manager_secret_version" "token" {
  count = local.vms_enabled ? 1 : 0

  secret      = google_secret_manager_secret.token[0].id
  secret_data = var.piap_token
}

resource "google_service_account" "vm" {
  count = local.vms_enabled ? 1 : 0

  project      = var.project_id
  account_id   = substr("${var.name}-vm", 0, 30)
  display_name = "piap node VMs (${var.name})"
}

resource "google_secret_manager_secret_iam_member" "vm" {
  count = local.vms_enabled ? 1 : 0

  project   = var.project_id
  secret_id = google_secret_manager_secret.token[0].secret_id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.vm[0].email}"
}

# Ingress: deny everything (overrides the default-allow-* rules of default networks).
resource "google_compute_firewall" "deny_ingress" {
  count = local.vms_enabled ? 1 : 0

  project     = var.project_id
  name        = "${var.name}-deny-ingress"
  network     = var.network
  direction   = "INGRESS"
  priority    = 1000
  target_tags = [local.network_tag]

  deny {
    protocol = "all"
  }

  source_ranges = ["0.0.0.0/0"]
}

# Egress: HTTPS only. The metadata server (DNS, NTP, credentials) is always reachable.
resource "google_compute_firewall" "allow_egress_https" {
  count = local.vms_enabled ? 1 : 0

  project            = var.project_id
  name               = "${var.name}-allow-egress-https"
  network            = var.network
  direction          = "EGRESS"
  priority           = 1000
  target_tags        = [local.network_tag]
  destination_ranges = ["0.0.0.0/0"]

  allow {
    protocol = "tcp"
    ports    = ["443"]
  }
}

resource "google_compute_firewall" "deny_egress" {
  count = local.vms_enabled ? 1 : 0

  project            = var.project_id
  name               = "${var.name}-deny-egress"
  network            = var.network
  direction          = "EGRESS"
  priority           = 65000
  target_tags        = [local.network_tag]
  destination_ranges = ["0.0.0.0/0"]

  deny {
    protocol = "all"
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

resource "google_compute_instance" "vm" {
  count = var.instance_count

  project      = var.project_id
  zone         = var.zone
  name         = local.node_names[count.index]
  machine_type = var.machine_type
  tags         = [local.network_tag]
  labels       = merge(local.labels, { variant = local.variant })

  boot_disk {
    initialize_params {
      image  = data.google_compute_image.ubuntu[0].self_link
      size   = var.root_disk_size_gb
      type   = "pd-balanced"
      labels = local.labels
    }
  }

  network_interface {
    subnetwork = var.subnetwork

    dynamic "access_config" {
      for_each = var.assign_public_ip ? [1] : []
      content {}
    }
  }

  dynamic "guest_accelerator" {
    for_each = local.gpu && var.gpu_type != null ? [1] : []
    content {
      type  = var.gpu_type
      count = var.gpu_count
    }
  }

  scheduling {
    on_host_maintenance = local.gpu ? "TERMINATE" : "MIGRATE"
    automatic_restart   = true
  }

  shielded_instance_config {
    enable_secure_boot          = !local.gpu
    enable_vtpm                 = true
    enable_integrity_monitoring = true
  }

  service_account {
    email  = google_service_account.vm[0].email
    scopes = ["cloud-platform"]
  }

  metadata = {
    user-data              = module.cloud_init[count.index].user_data
    enable-oslogin         = "TRUE"
    block-project-ssh-keys = "TRUE"
  }

  depends_on = [google_secret_manager_secret_version.token, google_secret_manager_secret_iam_member.vm]

  lifecycle {
    ignore_changes = [boot_disk[0].initialize_params[0].image]
  }
}
