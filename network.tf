resource "azurerm_resource_group" "avd" {
  name     = "${var.prefix}-rg"
  location = var.location

  tags = {
    Environment = "Production"
    Application = "Azure Virtual Desktop"
    ManagedBy   = "Terraform"
  }
}

resource "azurerm_virtual_network" "avd" {
  name                = "${var.prefix}-vnet"
  location            = azurerm_resource_group.avd.location
  resource_group_name = azurerm_resource_group.avd.name

  address_space = [
    "10.50.0.0/16"
  ]
}

resource "azurerm_subnet" "avd" {
  name                 = "session-hosts"
  resource_group_name  = azurerm_resource_group.avd.name
  virtual_network_name = azurerm_virtual_network.avd.name

  address_prefixes = [
    "10.50.1.0/24"
  ]
}

resource "azurerm_network_security_group" "avd" {
  name                = "${var.prefix}-nsg"
  location            = azurerm_resource_group.avd.location
  resource_group_name = azurerm_resource_group.avd.name
}

resource "azurerm_subnet_network_security_group_association" "avd" {
  subnet_id                 = azurerm_subnet.avd.id
  network_security_group_id = azurerm_network_security_group.avd.id
}