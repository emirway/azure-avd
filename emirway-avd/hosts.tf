resource "azurerm_network_interface" "host" {
  for_each            = local.hosts
  name                = "nic-${each.value.name}"
  resource_group_name = azurerm_resource_group.avd.name
  location            = var.location
  ip_configuration {
    name                          = "private"
    subnet_id                     = azurerm_subnet.hosts.id
    private_ip_address_allocation = "Dynamic"
  }
  tags = local.tags
}
resource "azurerm_windows_virtual_machine" "host" {
  for_each              = local.hosts
  name                  = each.value.name
  computer_name         = each.value.name
  resource_group_name   = azurerm_resource_group.avd.name
  location              = var.location
  size                  = each.value.size
  admin_username        = var.admin_username
  admin_password        = var.admin_password
  network_interface_ids = [azurerm_network_interface.host[each.key].id]
  license_type          = "Windows_Client"
  provision_vm_agent    = true
  secure_boot_enabled   = true
  vtpm_enabled          = true
  identity {
    type = "SystemAssigned"
  }
  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
    disk_size_gb         = var.os_disk_size_gb
  }
  source_image_reference {
    publisher = var.image.publisher
    offer     = var.image.offer
    sku       = var.image.sku
    version   = var.image.version
  }
  boot_diagnostics {}
  tags       = local.tags
  depends_on = [azurerm_subnet_nat_gateway_association.avd, azurerm_subnet_network_security_group_association.hosts]
}
resource "azurerm_virtual_machine_extension" "entra" {
  for_each                   = local.hosts
  name                       = "AADLoginForWindows"
  virtual_machine_id         = azurerm_windows_virtual_machine.host[each.key].id
  publisher                  = "Microsoft.Azure.ActiveDirectory"
  type                       = "AADLoginForWindows"
  type_handler_version       = "2.0"
  auto_upgrade_minor_version = true
  automatic_upgrade_enabled  = false
  tags                       = local.tags
}
resource "azurerm_virtual_machine_extension" "registration" {
  for_each                   = local.hosts
  name                       = "RegisterAVD"
  virtual_machine_id         = azurerm_windows_virtual_machine.host[each.key].id
  publisher                  = "Microsoft.Compute"
  type                       = "CustomScriptExtension"
  type_handler_version       = "1.10"
  auto_upgrade_minor_version = true
  protected_settings = jsonencode({
    commandToExecute = "powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command \"$ErrorActionPreference='Stop'; $b=[Convert]::FromBase64String('${base64gzip(templatefile("${path.module}/scripts/register-avd.ps1.tftpl", { token = azurerm_virtual_desktop_host_pool_registration_info.pool[each.value.pool].token }))}'); $m=[IO.MemoryStream]::new($b); $g=[IO.Compression.GzipStream]::new($m,[IO.Compression.CompressionMode]::Decompress); $r=[IO.StreamReader]::new($g); & ([ScriptBlock]::Create($r.ReadToEnd()))\""
  })
  depends_on = [azurerm_virtual_machine_extension.entra]
  tags       = local.tags
}
