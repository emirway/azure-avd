output "resource_group" {
  value = azurerm_resource_group.avd.name
}

output "workspace_name" {
  value = azurerm_virtual_desktop_workspace.avd.name
}

output "host_pool_name" {
  value = azurerm_virtual_desktop_host_pool.avd.name
}

output "session_host_name" {
  value = azurerm_windows_virtual_machine.session_host.name
}

output "avd_group" {
  value = azuread_group.avd_users.display_name
}

output "created_users" {
  description = "Users Terraform created during this deployment"

  value = keys(azuread_user.avd_user)
}

output "existing_users" {
  description = "Requested users that already existed"

  value = [
    for upn in keys(local.requested_users) :
    upn
    if contains(keys(local.existing_users), upn)
  ]
}

output "initial_user_passwords" {
  description = "Temporary passwords for users created by Terraform"

  sensitive = true

  value = {
    for upn, password in random_password.user_password :
    upn => password.result
  }
}

output "local_admin_password" {
  sensitive = true
  value     = random_password.local_admin.result
}