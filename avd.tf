resource "azurerm_virtual_desktop_workspace" "avd" {
  name                = "${var.prefix}-workspace"
  location            = azurerm_resource_group.avd.location
  resource_group_name = azurerm_resource_group.avd.name

  friendly_name = "EMIRWAY Remote Desktop"
  description   = "EMIRWAY Azure Virtual Desktop Workspace"
}

resource "azurerm_virtual_desktop_host_pool" "avd" {
  name                = "${var.prefix}-pool"
  location            = azurerm_resource_group.avd.location
  resource_group_name = azurerm_resource_group.avd.name

  type               = "Pooled"
  load_balancer_type = "BreadthFirst"

  preferred_app_group_type = "Desktop"

  maximum_sessions_allowed = 8

  start_vm_on_connect = true

  validate_environment = false

  friendly_name = "EMIRWAY Remote Team"

  description = "Pooled Windows 11 AVD environment"

  custom_rdp_properties = join(";", [
    "targetisaadjoined:i:1",
    "audiocapturemode:i:1",
    "audiomode:i:0",
    "redirectclipboard:i:1",
    "redirectprinters:i:1",
    "drivestoredirect:s:*"
  ])
}

resource "azurerm_virtual_desktop_application_group" "desktop" {
  name                = "${var.prefix}-desktop"
  location            = azurerm_resource_group.avd.location
  resource_group_name = azurerm_resource_group.avd.name

  type         = "Desktop"
  host_pool_id = azurerm_virtual_desktop_host_pool.avd.id

  friendly_name = "EMIRWAY Desktop"
  description   = "Full Windows desktop for EMIRWAY remote users"
}

resource "azurerm_virtual_desktop_workspace_application_group_association" "desktop" {
  workspace_id         = azurerm_virtual_desktop_workspace.avd.id
  application_group_id = azurerm_virtual_desktop_application_group.desktop.id
}

#
# Give the AVD group access to the desktop
#

resource "azurerm_role_assignment" "desktop_users" {
  scope                = azurerm_virtual_desktop_application_group.desktop.id
  role_definition_name = "Desktop Virtualization User"
  principal_id         = azuread_group.avd_users.object_id
}

# Host-pool registration token
resource "time_rotating" "registration" {
  rotation_days = 27
}

resource "azurerm_virtual_desktop_host_pool_registration_info" "avd" {
  hostpool_id = azurerm_virtual_desktop_host_pool.avd.id

  expiration_date = timeadd(
    time_rotating.registration.id,
    "48h"
  )
}