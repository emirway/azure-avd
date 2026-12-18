resource "azurerm_storage_account" "profiles" {
  count                           = var.create_profile_storage ? 1 : 0
  name                            = var.profile_storage_name
  resource_group_name             = azurerm_resource_group.avd.name
  location                        = var.location
  account_tier                    = "Premium"
  account_kind                    = "FileStorage"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  public_network_access_enabled   = false
  allow_nested_items_to_be_public = false
  https_traffic_only_enabled      = true
  azure_files_authentication {
    directory_type = "AADKERB"
  }
  share_properties {
    retention_policy {
      days = 14
    }
  }
  lifecycle {
    prevent_destroy = true
  }
  tags = local.tags
}
resource "azurerm_storage_share" "profiles" {
  for_each           = var.create_profile_storage ? var.pools : {}
  name               = "profiles-${each.key}"
  storage_account_id = azurerm_storage_account.profiles[0].id
  quota              = var.profile_share_quota_gb
  enabled_protocol   = "SMB"
  lifecycle {
    prevent_destroy = true
  }
}
resource "azurerm_role_assignment" "profiles" {
  for_each             = var.create_profile_storage ? var.pools : {}
  scope                = azurerm_storage_share.profiles[each.key].rbac_scope_id
  role_definition_name = "Storage File Data SMB Share Contributor"
  principal_id         = each.value.group_object_id
}
resource "azurerm_role_assignment" "profiles_admin" {
  for_each             = var.create_profile_storage && var.admin_group_object_id != null ? var.pools : {}
  scope                = azurerm_storage_share.profiles[each.key].rbac_scope_id
  role_definition_name = "Storage File Data SMB Share Elevated Contributor"
  principal_id         = var.admin_group_object_id
}
resource "azurerm_private_dns_zone" "files" {
  count               = var.create_profile_storage ? 1 : 0
  name                = "privatelink.file.core.windows.net"
  resource_group_name = azurerm_resource_group.avd.name
  tags                = local.tags
}
resource "azurerm_private_dns_zone_virtual_network_link" "files" {
  count                 = var.create_profile_storage ? 1 : 0
  name                  = "files-vnet-link"
  resource_group_name   = azurerm_resource_group.avd.name
  private_dns_zone_name = azurerm_private_dns_zone.files[0].name
  virtual_network_id    = azurerm_virtual_network.avd.id
  registration_enabled  = false
  tags                  = local.tags
}
resource "azurerm_private_endpoint" "files" {
  count               = var.create_profile_storage ? 1 : 0
  name                = "pe-${local.name}-files"
  location            = var.location
  resource_group_name = azurerm_resource_group.avd.name
  subnet_id           = azurerm_subnet.endpoints.id
  private_service_connection {
    name                           = "files"
    private_connection_resource_id = azurerm_storage_account.profiles[0].id
    subresource_names              = ["file"]
    is_manual_connection           = false
  }
  private_dns_zone_group {
    name                 = "files"
    private_dns_zone_ids = [azurerm_private_dns_zone.files[0].id]
  }
  tags = local.tags
}
resource "azurerm_virtual_machine_run_command" "fslogix" {
  for_each           = var.enable_fslogix ? local.hosts : {}
  name               = "ConfigureFSLogix"
  location           = var.location
  virtual_machine_id = azurerm_windows_virtual_machine.host[each.key].id
  source {
    script = templatefile("${path.module}/scripts/configure-fslogix.ps1.tftpl", {
      unc     = "\\\\${var.profile_storage_name}.file.core.windows.net\\${azurerm_storage_share.profiles[each.value.pool].name}"
      size_mb = var.profile_size_mb
    })
  }
  depends_on = [azurerm_virtual_machine_extension.registration, azurerm_private_endpoint.files, azurerm_private_dns_zone_virtual_network_link.files, azurerm_role_assignment.profiles]
  tags       = local.tags
}
