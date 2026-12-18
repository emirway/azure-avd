data "azurerm_client_config" "current" {}
data "azurerm_subscription" "current" {}
output "azure_subscription" {
  value = {
    name      = data.azurerm_subscription.current.display_name
    id        = data.azurerm_subscription.current.subscription_id
    tenant_id = data.azurerm_subscription.current.tenant_id
    state     = data.azurerm_subscription.current.state
  }
}
output "resource_group" {
  value = azurerm_resource_group.avd.name
}
output "workspace_id" {
  value = azurerm_virtual_desktop_workspace.avd.id
}
output "host_pools" {
  value = { for k, v in azurerm_virtual_desktop_host_pool.pool : k => v.name }
}
output "vm_names" {
  value = sort([for v in azurerm_windows_virtual_machine.host : v.name])
}
output "outbound_public_ip" {
  value = azurerm_public_ip.nat.ip_address
}
output "profile_shares" {
  value = { for k, v in azurerm_storage_share.profiles : k => "\\\\${var.profile_storage_name}.file.core.windows.net\\${v.name}" }
}
output "web_client" {
  value = "https://windows.cloud.microsoft/"
}
