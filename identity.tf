#
# Read existing tenant users.
#
# This allows Terraform to avoid recreating an account
# if it already exists on a later deployment.
#

data "azuread_users" "existing" {
  return_all = true
}

locals {
  requested_users = {
    for upn, user in var.avd_users :
    lower(upn) => user
  }

  existing_users = {
    for user in data.azuread_users.existing.users :
    lower(user.user_principal_name) => user
  }

  #
  # Only users that do NOT already exist
  #
  users_to_create = {
    for upn, user in local.requested_users :
    upn => user
    if !contains(keys(local.existing_users), upn)
  }
}

#
# Generate a different temporary password for each new account
#

resource "random_password" "user_password" {
  for_each = local.users_to_create

  length           = 24
  special          = true
  override_special = "!@#%*-_"
}

#
# Create missing Entra users
#

resource "azuread_user" "avd_user" {
  for_each = local.users_to_create

  user_principal_name = each.key
  display_name        = each.value.display_name

  mail_nickname = split("@", each.key)[0]

  password = random_password.user_password[each.key].result

  force_password_change = true
  account_enabled       = true
}

#
# AVD security group
#

resource "azuread_group" "avd_users" {
  display_name     = "AVD-Remote-Team"
  security_enabled = true
}

#
# Combine existing users + newly created users
#

locals {
  final_user_ids = {
    for upn, config in local.requested_users :

    upn => (
      contains(keys(local.existing_users), upn)
      ? local.existing_users[upn].object_id
      : azuread_user.avd_user[upn].object_id
    )
  }
}

resource "azuread_group_member" "avd_users" {
  for_each = local.final_user_ids

  group_object_id  = azuread_group.avd_users.object_id
  member_object_id = each.value
}