resource "random_password" "local_admin" {
  length           = 24
  special          = true
  override_special = "!@#%*-_"
}

resource "azurerm_network_interface" "session_host" {
  name                = "${var.prefix}-sh01-nic"
  location            = azurerm_resource_group.avd.location
  resource_group_name = azurerm_resource_group.avd.name

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.avd.id
    private_ip_address_allocation = "Dynamic"
  }
}

resource "azurerm_windows_virtual_machine" "session_host" {
  name                = "AVD-SH01"
  computer_name       = "AVDSH01"

  resource_group_name = azurerm_resource_group.avd.name
  location            = azurerm_resource_group.avd.location

  size = var.vm_size

  admin_username = var.local_admin_username
  admin_password = random_password.local_admin.result

  network_interface_ids = [
    azurerm_network_interface.session_host.id
  ]

  identity {
    type = "SystemAssigned"
  }

  secure_boot_enabled = true
  vtpm_enabled        = true

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"

    disk_size_gb = 128
  }

  source_image_reference {
    publisher = "MicrosoftWindowsDesktop"
    offer     = "windows-11"
    sku       = "win11-24h2-avd"
    version   = "latest"
  }

  patch_assessment_mode = "AutomaticByPlatform"
  patch_mode            = "AutomaticByPlatform"

  tags = {
    Application = "Azure Virtual Desktop"
    ManagedBy   = "Terraform"
  }
}

resource "azurerm_virtual_machine_extension" "entra_login" {
  name = "AADLoginForWindows"

  virtual_machine_id = azurerm_windows_virtual_machine.session_host.id

  publisher = "Microsoft.Azure.ActiveDirectory"
  type      = "AADLoginForWindows"

  type_handler_version = "2.2"

  automatic_upgrade_enabled = true
}

resource "azurerm_role_assignment" "vm_user_login" {
  scope = azurerm_resource_group.avd.id

  role_definition_name = "Virtual Machine User Login"

  principal_id = azuread_group.avd_users.object_id
}