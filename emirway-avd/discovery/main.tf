terraform {
  required_version = ">= 1.8.0, < 2.0.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "= 4.66.0"
    }
  }
}
# Authenticate using the selected Azure CLI subscription or ARM_* environment variables.
# No Azure provider auto-registration: discovery is intentionally read-only.
provider "azurerm" {
  features {}
  resource_provider_registrations = "none"
}
data "azurerm_client_config" "current" {}
data "azurerm_subscription" "current" {}
output "subscription" {
  value = {
    name                    = data.azurerm_subscription.current.display_name
    id                      = data.azurerm_subscription.current.subscription_id
    tenant_id               = data.azurerm_subscription.current.tenant_id
    state                   = data.azurerm_subscription.current.state
    authenticated_object_id = data.azurerm_client_config.current.object_id
  }
}
