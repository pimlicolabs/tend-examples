# The accounts. tend makes them and keeps their groups. The name and the password are only
# the first ones: users change them in the browser, and tend never does.

variable "users" { type = map(object({ name = string, groups = set(string) })) }

exec "user" {
  for_each = merge(var.users, {
    admin  = { name = "Administrator", groups = toset(["admin"]) }
    verify = { name = "For ./verify", groups = toset([]) }
  })
  unless     = "occ user:info ${each.key} --output json | jq -e '.enabled and (.groups | sort) == ($ENV.WANTED | fromjson)'"
  command    = file("user.sh")
  undo       = "occ user:disable ${each.key}" # deleting an account deletes its files too
  depends_on = exec.apps
  env = {
    ACCOUNT = each.key
    NAME    = each.value.name
    WANTED  = jsonencode(sort(tolist(each.value.groups)))
    OC_PASS = sensitive(trimspace(file("../../secrets/users/${each.key}")))
  }

  lifecycle { on_remove = "delete" } # run undo also for an account from a backup
}
