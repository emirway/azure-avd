resource "azurerm_log_analytics_workspace" "avd" {
  name                = "log-${local.name}"
  resource_group_name = azurerm_resource_group.avd.name
  location            = var.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}
locals {
  diagnostics = merge(
    { workspace = azurerm_virtual_desktop_workspace.avd.id },
    { for k, v in azurerm_virtual_desktop_host_pool.pool : "hp-${k}" => v.id },
    { for k, v in azurerm_virtual_desktop_application_group.desktop : "dag-${k}" => v.id }
  )
}
data "azurerm_monitor_diagnostic_categories" "avd" {
  for_each    = local.diagnostics
  resource_id = each.value
}
resource "azurerm_monitor_diagnostic_setting" "avd" {
  for_each                   = local.diagnostics
  name                       = "avd-logs"
  target_resource_id         = each.value
  log_analytics_workspace_id = azurerm_log_analytics_workspace.avd.id
  dynamic "enabled_log" {
    for_each = toset(data.azurerm_monitor_diagnostic_categories.avd[each.key].log_category_types)
    content {
      category = enabled_log.value
    }
  }
}
resource "azurerm_role_assignment" "autoscale" {
  count                = var.enable_autoscale ? 1 : 0
  scope                = data.azurerm_subscription.current.id
  role_definition_name = "Desktop Virtualization Power On Off Contributor"
  principal_id         = var.avd_service_principal_object_id
}
resource "azurerm_virtual_desktop_scaling_plan" "avd" {
  count               = var.enable_autoscale ? 1 : 0
  name                = "scale-${local.name}"
  resource_group_name = azurerm_resource_group.avd.name
  location            = var.location
  time_zone           = var.scaling_time_zone
  schedule {
    name                                 = "Daily"
    days_of_week                         = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
    ramp_up_start_time                   = "05:00"
    ramp_up_load_balancing_algorithm     = "BreadthFirst"
    ramp_up_minimum_hosts_percent        = 50
    ramp_up_capacity_threshold_percent   = 70
    peak_start_time                      = "07:00"
    peak_load_balancing_algorithm        = "BreadthFirst"
    ramp_down_start_time                 = "19:00"
    ramp_down_load_balancing_algorithm   = "DepthFirst"
    ramp_down_minimum_hosts_percent      = 25
    ramp_down_force_logoff_users         = false
    ramp_down_wait_time_minutes          = 60
    ramp_down_notification_message       = "Please save your work."
    ramp_down_capacity_threshold_percent = 70
    ramp_down_stop_hosts_when            = "ZeroSessions"
    off_peak_start_time                  = "22:00"
    off_peak_load_balancing_algorithm    = "DepthFirst"
  }
  dynamic "host_pool" {
    for_each = azurerm_virtual_desktop_host_pool.pool
    content {
      hostpool_id          = host_pool.value.id
      scaling_plan_enabled = true
    }
  }
  depends_on = [azurerm_role_assignment.autoscale]
  tags       = local.tags
}
