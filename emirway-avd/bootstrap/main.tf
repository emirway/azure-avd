terraform {
  required_version = ">= 1.8.0, < 2.0.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "= 4.66.0"
    }
  }
  # Deliberately local: a backend cannot create itself. Protect this state.
}
variable "location" {
  type    = string
  default = "centralus"
}
variable "prefix" {
  type    = string
  default = "emr"
  validation {
    condition     = can(regex("^[a-z][a-z0-9]{1,4}$", var.prefix))
    error_message = "Prefix must be 2–5 lowercase alphanumeric characters."
  }
}
variable "storage_account_name" {
  type    = string
  default = null
}
variable "state_key" {
  type    = string
  default = "avd/prod.tfstate"
}
provider "azurerm" {
  features {
    resource_group {
      prevent_deletion_if_contains_resources = true
    }
  }
  storage_use_azuread = true
}
data "azurerm_subscription" "current" {}
data "azurerm_client_config" "current" {}
locals {
  account_name = coalesce(var.storage_account_name, "${var.prefix}tf${substr(sha256(data.azurerm_subscription.current.subscription_id), 0, 16)}")
}
resource "azurerm_resource_group" "state" {
  name     = "rg-${var.prefix}-tfstate"
  location = var.location
  lifecycle {
    prevent_destroy = true
  }
}
resource "azurerm_storage_account" "state" {
  name                            = local.account_name
  resource_group_name             = azurerm_resource_group.state.name
  location                        = azurerm_resource_group.state.location
  account_kind                    = "StorageV2"
  account_tier                    = "Standard"
  account_replication_type        = "ZRS"
  min_tls_version                 = "TLS1_2"
  https_traffic_only_enabled      = true
  allow_nested_items_to_be_public = false
  shared_access_key_enabled       = false
  blob_properties {
    versioning_enabled = true
    delete_retention_policy {
      days = 30
    }
    container_delete_retention_policy {
      days = 30
    }
  }
  lifecycle {
    prevent_destroy = true
  }
}
resource "azurerm_storage_container" "state" {
  name                  = "tfstate"
  storage_account_id    = azurerm_storage_account.state.id
  container_access_type = "private"
  lifecycle {
    prevent_destroy = true
  }
}
resource "azurerm_role_assignment" "state_access" {
  scope                = "${azurerm_storage_account.state.id}/blobServices/default/containers/${azurerm_storage_container.state.name}"
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = data.azurerm_client_config.current.object_id
}
output "subscription" {
  value = {
    name      = data.azurerm_subscription.current.display_name
    id        = data.azurerm_subscription.current.subscription_id
    tenant_id = data.azurerm_subscription.current.tenant_id
    state     = data.azurerm_subscription.current.state
  }
}
output "backend_config" {
  value = <<-EOT
  resource_group_name  = "${azurerm_resource_group.state.name}"
  storage_account_name = "${azurerm_storage_account.state.name}"
  container_name       = "${azurerm_storage_container.state.name}"
  key                  = "${var.state_key}"
  subscription_id      = "${data.azurerm_subscription.current.subscription_id}"
  tenant_id            = "${data.azurerm_subscription.current.tenant_id}"
  use_azuread_auth     = true
  EOT
}
