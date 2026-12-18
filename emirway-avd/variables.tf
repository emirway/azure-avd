variable "subscription_id" {
  type    = string
  default = null
}
variable "tenant_id" {
  type    = string
  default = null
}
variable "prefix" {
  type    = string
  default = "emr"
  validation {
    condition     = can(regex("^[a-z][a-z0-9]{1,4}$", var.prefix))
    error_message = "Use 2–5 lowercase letters/digits, starting with a letter."
  }
}
variable "environment" {
  type    = string
  default = "prod"
}
variable "location" {
  type    = string
  default = "centralus"
}
variable "network_cidr" {
  type    = string
  default = "10.70.0.0/16"
}
variable "session_subnet_cidr" {
  type    = string
  default = "10.70.1.0/24"
}
variable "endpoint_subnet_cidr" {
  type    = string
  default = "10.70.2.0/24"
}
variable "admin_username" {
  type    = string
  default = "avdlocaladmin"
}
variable "admin_password" {
  type      = string
  sensitive = true
  validation {
    condition     = length(var.admin_password) >= 16 && length(var.admin_password) <= 123
    error_message = "Use a unique strong 16–123 character password meeting Azure Windows complexity requirements."
  }
}
variable "admin_group_object_id" {
  type     = string
  default  = null
  nullable = true
}
variable "pools" {
  type = map(object({
    group_object_id = string
    host_count      = number
    vm_size         = optional(string, "Standard_D8as_v5")
    max_sessions    = optional(number, 8)
    load_balancer   = optional(string, "BreadthFirst")
  }))
  validation {
    condition     = length(var.pools) > 0 && alltrue([for k, p in var.pools : can(regex("^[a-z][a-z0-9]{0,5}$", k)) && can(regex("^[0-9a-fA-F-]{36}$", p.group_object_id)) && p.host_count >= 0 && p.host_count <= 99 && floor(p.host_count) == p.host_count && p.max_sessions >= 1 && floor(p.max_sessions) == p.max_sessions && contains(["BreadthFirst", "DepthFirst"], p.load_balancer)])
    error_message = "Pool keys: 1–6 lowercase alphanumerics starting with a letter. Group IDs required; 0–99 hosts; positive integer max_sessions."
  }
}
variable "image" {
  type = object({
    publisher = string
    offer     = string
    sku       = string
    version   = string
  })
  default = {
    publisher = "microsoftwindowsdesktop"
    offer     = "windows-11"
    sku       = "win11-25h2-avd"
    version   = "latest"
  }
}
variable "os_disk_size_gb" {
  type    = number
  default = 128
}
variable "sso_enabled" {
  type    = bool
  default = true
}
variable "allow_clipboard" {
  type    = bool
  default = false
}
variable "allow_printers" {
  type    = bool
  default = false
}
variable "create_profile_storage" {
  type    = bool
  default = false
}
variable "enable_fslogix" {
  type    = bool
  default = false
}
variable "profile_storage_name" {
  type    = string
  default = ""
}
variable "profile_share_quota_gb" {
  type    = number
  default = 1024
}
variable "profile_size_mb" {
  type    = number
  default = 30000
}
variable "enable_autoscale" {
  type    = bool
  default = false
}
variable "avd_service_principal_object_id" {
  type    = string
  default = ""
}
variable "scaling_time_zone" {
  type    = string
  default = "Central Standard Time"
}
variable "tags" {
  type    = map(string)
  default = {}
}
