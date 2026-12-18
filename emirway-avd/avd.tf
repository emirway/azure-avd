resource "azurerm_virtual_desktop_workspace" "avd" {
  name                = "ws-${local.name}"
  resource_group_name = azurerm_resource_group.avd.name
  location            = var.location
  friendly_name       = "EMIRWAY Virtual Desktops"
  tags                = local.tags
}
resource "azurerm_virtual_desktop_host_pool" "pool" {
  for_each                 = var.pools
  name                     = "hp-${local.name}-${each.key}"
  resource_group_name      = azurerm_resource_group.avd.name
  location                 = var.location
  type                     = "Pooled"
  load_balancer_type       = each.value.load_balancer
  maximum_sessions_allowed = each.value.max_sessions
  preferred_app_group_type = "Desktop"
  start_vm_on_connect      = false
  custom_rdp_properties = join("", [
    var.sso_enabled ? "enablerdsaadauth:i:1;" : "targetisaadjoined:i:1;",
    "redirectclipboard:i:${var.allow_clipboard ? 1 : 0};",
    "redirectprinters:i:${var.allow_printers ? 1 : 0};",
    "drivestoredirect:s:;devicestoredirect:s:;usbdevicestoredirect:s:;redirectcomports:i:0;redirectsmartcards:i:0;"
  ])
  tags = local.tags
}
resource "azurerm_virtual_desktop_application_group" "desktop" {
  for_each            = var.pools
  name                = "dag-${local.name}-${each.key}"
  resource_group_name = azurerm_resource_group.avd.name
  location            = var.location
  type                = "Desktop"
  host_pool_id        = azurerm_virtual_desktop_host_pool.pool[each.key].id
  friendly_name       = "EMIRWAY ${title(each.key)}"
  tags                = local.tags
}
resource "azurerm_virtual_desktop_workspace_application_group_association" "desktop" {
  for_each             = var.pools
  workspace_id         = azurerm_virtual_desktop_workspace.avd.id
  application_group_id = azurerm_virtual_desktop_application_group.desktop[each.key].id
}
resource "azurerm_role_assignment" "desktop" {
  for_each             = var.pools
  scope                = azurerm_virtual_desktop_application_group.desktop[each.key].id
  role_definition_name = "Desktop Virtualization User"
  principal_id         = each.value.group_object_id
}
resource "azurerm_role_assignment" "vm_user" {
  for_each             = local.hosts
  scope                = azurerm_windows_virtual_machine.host[each.key].id
  role_definition_name = "Virtual Machine User Login"
  principal_id         = var.pools[each.value.pool].group_object_id
}
resource "azurerm_role_assignment" "vm_admin" {
  for_each             = var.admin_group_object_id == null ? {} : local.hosts
  scope                = azurerm_windows_virtual_machine.host[each.key].id
  role_definition_name = "Virtual Machine Administrator Login"
  principal_id         = var.admin_group_object_id
}
resource "time_rotating" "registration" {
  for_each      = var.pools
  rotation_days = 1
}
resource "azurerm_virtual_desktop_host_pool_registration_info" "pool" {
  for_each        = var.pools
  hostpool_id     = azurerm_virtual_desktop_host_pool.pool[each.key].id
  expiration_date = timeadd(time_rotating.registration[each.key].rfc3339, "47h")
}
