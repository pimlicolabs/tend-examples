# tend has no type for Nextcloud accounts. Only occ user:add needs the first password.
# After that users change their name and password in the browser.

variable "users" { type = map(object({ name = string, groups = set(string) })) }

locals {
  accounts = merge(var.users, {
    admin  = { name = "Administrator", groups = toset(["admin"]) }
    verify = { name = "For ./verify", groups = toset([]) }
  })
}

exec "user" {
  for_each   = local.accounts
  unless     = "occ user:info \"$ACCOUNT\""
  command    = "occ user:add --password-from-env --display-name \"$NAME\" \"$ACCOUNT\""
  undo       = "occ user:disable \"$ACCOUNT\"" # deleting an account deletes its files too
  depends_on = exec.apps
  env = {
    ACCOUNT = each.key
    NAME    = each.value.name
    OC_PASS = ephemeral(trimspace(sensitive(file("../secrets/users/${each.key}"))))
  }

  lifecycle { on_remove = "delete" } # run undo also for an account from a backup
}

# Re-enabling an account and changing its groups work without the initial password.
exec "user_access" {
  for_each     = local.accounts
  unless       = "occ user:info \"$ACCOUNT\" --output json | jq -e '.enabled and (.groups | sort) == ($ENV.WANTED | fromjson)'"
  command      = file("user.sh")
  irreversible = true # exec.user disables the account when it leaves the list
  depends_on   = exec.user
  env = {
    ACCOUNT = each.key
    WANTED  = jsonencode(sort(tolist(each.value.groups)))
  }
}
