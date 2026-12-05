data "aws_region" "current" {
  region = var.region
}

data "aws_partition" "current" {}

data "aws_subnet" "first" {
  region = var.region
  id     = var.subnet_ids[0]
}

data "aws_ssm_parameter" "ubuntu" {
  count = local.vms_enabled && var.ami_id == null ? 1 : 0

  region = var.region
  name   = "/aws/service/canonical/ubuntu/server/24.04/stable/current/${var.architecture}/hvm/ebs-gp3/ami-id"
}

# Token in Secrets Manager; the VMs read it with their instance role at every start.
resource "aws_secretsmanager_secret" "token" {
  count = local.vms_enabled ? 1 : 0

  region                  = var.region
  name_prefix             = "${var.name}-token-"
  description             = "piap server token for ${var.name}"
  recovery_window_in_days = var.secret_recovery_window_days
  tags                    = local.tags
}

resource "aws_secretsmanager_secret_version" "token" {
  count = local.vms_enabled ? 1 : 0

  region        = var.region
  secret_id     = aws_secretsmanager_secret.token[0].id
  secret_string = var.piap_token
}

data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "vm" {
  count = local.vms_enabled ? 1 : 0

  name_prefix        = "${var.name}-vm-"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
  tags               = local.tags
}

data "aws_iam_policy_document" "read_token" {
  count = local.vms_enabled ? 1 : 0

  statement {
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [aws_secretsmanager_secret.token[0].arn]
  }
}

resource "aws_iam_role_policy" "read_token" {
  count = local.vms_enabled ? 1 : 0

  name   = "read-piap-token"
  role   = aws_iam_role.vm[0].id
  policy = data.aws_iam_policy_document.read_token[0].json
}

resource "aws_iam_instance_profile" "vm" {
  count = local.vms_enabled ? 1 : 0

  name_prefix = "${var.name}-vm-"
  role        = aws_iam_role.vm[0].name
  tags        = local.tags
}

# No ingress rule at all: the node only opens outbound HTTPS connections.
resource "aws_security_group" "vm" {
  count = local.vms_enabled ? 1 : 0

  region      = var.region
  name_prefix = "${var.name}-"
  description = "piap node: no inbound, egress 443 only"
  vpc_id      = data.aws_subnet.first.vpc_id
  tags        = merge(local.tags, { Name = var.name })

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_vpc_security_group_egress_rule" "https_ipv4" {
  count = local.vms_enabled ? 1 : 0

  region            = var.region
  security_group_id = aws_security_group.vm[0].id
  description       = "HTTPS to api.piap.io, models.piap.io, registry.piap.io and OS packages"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"
  tags              = local.tags
}

resource "aws_vpc_security_group_egress_rule" "https_ipv6" {
  count = local.vms_enabled ? 1 : 0

  region            = var.region
  security_group_id = aws_security_group.vm[0].id
  description       = "HTTPS over IPv6"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv6         = "::/0"
  tags              = local.tags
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

resource "aws_instance" "vm" {
  count = var.instance_count

  region                      = var.region
  ami                         = coalesce(var.ami_id, try(nonsensitive(data.aws_ssm_parameter.ubuntu[0].value), null))
  instance_type               = var.instance_type
  subnet_id                   = var.subnet_ids[count.index % length(var.subnet_ids)]
  vpc_security_group_ids      = [aws_security_group.vm[0].id]
  iam_instance_profile        = aws_iam_instance_profile.vm[0].name
  associate_public_ip_address = var.associate_public_ip
  key_name                    = var.key_name
  user_data_base64            = module.cloud_init[count.index].user_data_base64
  user_data_replace_on_change = true

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = var.root_disk_size_gb
    encrypted   = true
    tags        = merge(local.tags, { Name = local.node_names[count.index] })
  }

  tags = merge(local.tags, {
    Name    = local.node_names[count.index]
    variant = local.variant
  })

  depends_on = [aws_secretsmanager_secret_version.token, aws_iam_role_policy.read_token]

  lifecycle {
    ignore_changes = [ami]
  }
}
