locals {
  name = "${var.prefix}-avd-${var.environment}"
  tags = merge(var.tags, { project = "avd", environment = var.environment, managed_by = "terraform" })
  hosts = merge([for pool, cfg in var.pools : {
    for i in range(cfg.host_count) : "${pool}-${format("%02d", i + 1)}" => {
      pool = pool
      name = "${var.prefix}-${pool}-${format("%02d", i + 1)}"
      size = cfg.vm_size
    }
  }]...)
  user_groups = toset([for p in var.pools : p.group_object_id])
}
resource "terraform_data" "constraints" {
  lifecycle {
    precondition {
      condition     = !var.enable_fslogix || var.create_profile_storage
      error_message = "Create profile storage before enabling FSLogix."
    }
    precondition {
      condition     = var.enable_fslogix || alltrue([for p in var.pools : p.host_count <= 1])
      error_message = "Multiple hosts per pool require enabled FSLogix and completed share permissions."
    }
    precondition {
      condition     = !var.create_profile_storage || can(regex("^[a-z0-9]{3,24}$", var.profile_storage_name))
      error_message = "Provide a unique 3–24 character lowercase alphanumeric storage account name."
    }
    precondition {
      condition     = !var.enable_autoscale || can(regex("^[0-9a-fA-F-]{36}$", var.avd_service_principal_object_id))
      error_message = "Autoscale needs the AVD enterprise application object ID."
    }
  }
}
resource "azurerm_resource_group" "avd" {
  name       = "rg-${local.name}"
  location   = var.location
  tags       = local.tags
  depends_on = [terraform_data.constraints]
}
resource "azurerm_virtual_network" "avd" {
  name                = "vnet-${local.name}"
  resource_group_name = azurerm_resource_group.avd.name
  location            = var.location
  address_space       = [var.network_cidr]
  tags                = local.tags
}
resource "azurerm_subnet" "hosts" {
  name                            = "session-hosts"
  resource_group_name             = azurerm_resource_group.avd.name
  virtual_network_name            = azurerm_virtual_network.avd.name
  address_prefixes                = [var.session_subnet_cidr]
  default_outbound_access_enabled = false
}
resource "azurerm_subnet" "endpoints" {
  name                            = "private-endpoints"
  resource_group_name             = azurerm_resource_group.avd.name
  virtual_network_name            = azurerm_virtual_network.avd.name
  address_prefixes                = [var.endpoint_subnet_cidr]
  default_outbound_access_enabled = false
}
resource "azurerm_network_security_group" "hosts" {
  name                = "nsg-${local.name}"
  resource_group_name = azurerm_resource_group.avd.name
  location            = var.location
  tags                = local.tags
  security_rule {
    name                       = "deny-inbound-rdp"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "3389"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
  security_rule {
    name                       = "deny-all-inbound"
    priority                   = 200
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}
resource "azurerm_subnet_network_security_group_association" "hosts" {
  subnet_id                 = azurerm_subnet.hosts.id
  network_security_group_id = azurerm_network_security_group.hosts.id
}
resource "azurerm_public_ip" "nat" {
  name                = "pip-${local.name}"
  resource_group_name = azurerm_resource_group.avd.name
  location            = var.location
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}
resource "azurerm_nat_gateway" "avd" {
  name                = "nat-${local.name}"
  resource_group_name = azurerm_resource_group.avd.name
  location            = var.location
  sku_name            = "Standard"
  tags                = local.tags
}
resource "azurerm_nat_gateway_public_ip_association" "avd" {
  nat_gateway_id       = azurerm_nat_gateway.avd.id
  public_ip_address_id = azurerm_public_ip.nat.id
}
resource "azurerm_subnet_nat_gateway_association" "avd" {
  subnet_id      = azurerm_subnet.hosts.id
  nat_gateway_id = azurerm_nat_gateway.avd.id
  depends_on     = [azurerm_nat_gateway_public_ip_association.avd]
}
