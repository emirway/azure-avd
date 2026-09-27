variable "subscription_id" {
  description = "Azure Subscription ID"
  type        = string
}

variable "tenant_id" {
  description = "Microsoft Entra Tenant ID"
  type        = string
}

variable "location" {
  description = "Azure region"
  type        = string
  default     = "westus2"
}

variable "prefix" {
  description = "Resource naming prefix"
  type        = string
  default     = "emirway-avd"
}

variable "vm_size" {
  description = "AVD session host VM size"
  type        = string
  default     = "Standard_D4as_v5"
}

variable "avd_users" {
  description = "Users who should exist and have access to AVD"

  type = map(object({
    display_name = string
  }))

  default = {
    "ksultan@emirway.com" = {
      display_name = "Kanatbek Sultanov"
    }

    "alan.usher@emirway.com" = {
      display_name = "Alan Usher"
    }

    "max.miller@hemilane.com" = {
      display_name = "Max Miller"
    }
  }
}

variable "local_admin_username" {
  type        = string
  description = "Local emergency/admin account on the session host"
  default     = "avdlocaladmin"
}