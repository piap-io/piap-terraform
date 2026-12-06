locals {
  variant = coalesce(var.variant, var.gpu ? "cuda" : "cpu")
  env     = var.node_env

  on = ["on", "true", "1", "yes"]

  # Settings with their own chart value (the chart writes the env var itself); the rest go to extraEnv.
  mapped = ["PIAP_NETWORK", "PIAP_MODELS", "PIAP_MAX_MEMORY_PERCENT", "PIAP_DISK_GB", "PIAP_MAX_CONCURRENT", "PIAP_DAILY_TOKENS", "PIAP_HOURS", "PIAP_DAYS", "TZ", "PIAP_YIELD", "PIAP_OWN_USE", "PIAP_NETWORKS", "PIAP_LOCATION", "PIAP_REGION", "PIAP_GRACE_SECONDS", "PIAP_LOG_FORMAT", "PIAP_LOG_LEVEL", "PIAP_ACCELERATION"]

  list = { for k in ["PIAP_MODELS", "PIAP_NETWORKS"] : k => [for x in split(",", lookup(local.env, k, "")) : trimspace(x) if trimspace(x) != ""] }

  policy = merge(
    contains(keys(local.env), "PIAP_MODELS") ? { models = local.list["PIAP_MODELS"] } : {},
    contains(keys(local.env), "PIAP_MAX_MEMORY_PERCENT") ? { maxMemoryPercent = tonumber(local.env["PIAP_MAX_MEMORY_PERCENT"]) } : {},
    contains(keys(local.env), "PIAP_DISK_GB") ? { diskGB = tonumber(local.env["PIAP_DISK_GB"]) } : {},
    contains(keys(local.env), "PIAP_MAX_CONCURRENT") ? { maxConcurrent = tonumber(local.env["PIAP_MAX_CONCURRENT"]) } : {},
    contains(keys(local.env), "PIAP_DAILY_TOKENS") ? { dailyTokens = tonumber(local.env["PIAP_DAILY_TOKENS"]) } : {},
    contains(keys(local.env), "PIAP_HOURS") ? { hours = local.env["PIAP_HOURS"] } : {},
    contains(keys(local.env), "PIAP_DAYS") ? { days = local.env["PIAP_DAYS"] } : {},
    contains(keys(local.env), "TZ") ? { timezone = local.env["TZ"] } : {},
    contains(keys(local.env), "PIAP_YIELD") ? { yieldToOthers = contains(local.on, lower(local.env["PIAP_YIELD"])) } : {},
    contains(keys(local.env), "PIAP_OWN_USE") ? { ownUse = contains(local.on, lower(local.env["PIAP_OWN_USE"])) } : {},
    contains(keys(local.env), "PIAP_NETWORKS") ? { networks = local.list["PIAP_NETWORKS"] } : {},
    contains(keys(local.env), "PIAP_LOCATION") ? { location = local.env["PIAP_LOCATION"] } : {},
    contains(keys(local.env), "PIAP_REGION") ? { region = local.env["PIAP_REGION"] } : {},
  )

  values = merge(
    length(local.policy) > 0 ? { policy = local.policy } : {},
    var.name != "" ? { name = var.name } : {},
    contains(keys(local.env), "PIAP_GRACE_SECONDS") ? { graceSeconds = tonumber(local.env["PIAP_GRACE_SECONDS"]) } : {},
    contains(keys(local.env), "PIAP_LOG_FORMAT") ? { logFormat = local.env["PIAP_LOG_FORMAT"] } : {},
    contains(keys(local.env), "PIAP_LOG_LEVEL") ? { logLevel = local.env["PIAP_LOG_LEVEL"] } : {},
    contains(keys(local.env), "PIAP_ACCELERATION") ? { acceleration = local.env["PIAP_ACCELERATION"] } : {},
    { extraEnv = [for k in sort(keys(local.env)) : { name = k, value = local.env[k] } if !contains(local.mapped, k)] },
  )
}

module "chart" {
  source = "../piap-chart"

  piap_token                   = var.piap_token
  namespace                    = var.namespace
  create_namespace             = var.create_namespace
  release_name                 = var.release_name
  chart_version                = var.image_version
  variant                      = local.variant
  replicas                     = var.replicas
  network                      = lookup(local.env, "PIAP_NETWORK", "prod")
  gpu_count                    = var.gpu_count
  persistence_size             = var.persistence_size
  storage_class                = var.storage_class
  node_selector                = var.node_selector
  tolerations                  = var.tolerations
  network_policy               = var.network_policy
  service_monitor              = var.service_monitor
  install_nvidia_device_plugin = var.install_nvidia_device_plugin
  extra_values                 = concat([yamlencode(local.values)], var.extra_values)
  wait                         = var.wait
  timeout                      = var.timeout
}
