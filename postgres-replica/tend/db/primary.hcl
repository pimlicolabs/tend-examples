# What only the primary makes. Replicas get the roles and the database with the
# data, so when another machine becomes the primary, this one forgets them.

provider "postgres" {}

locals {
  slots = local.is_primary ? join(" ", sort([for name in keys(fleet.groups.replica) : replace(name, "-", "_")])) : ""
}

postgres_role "replicator" {
  when        = local.is_primary
  name        = "replicator"
  replication = true
  password    = sensitive(trimspace(file("../../secrets/replicator.password")))
  depends_on  = [systemd_service.postgresql, exec.role]

  lifecycle { on_remove = "forget" }
}

postgres_role "app" {
  when       = local.is_primary
  name       = "app"
  password   = sensitive(trimspace(file("../../secrets/app.password")))
  depends_on = [systemd_service.postgresql, exec.role]

  lifecycle { on_remove = "forget" }
}

postgres_database "app" {
  when       = local.is_primary
  name       = "app"
  owner      = "app"
  depends_on = postgres_role.app

  lifecycle { on_remove = "forget" }
}

# One slot for each replica, so that the primary keeps the WAL which that one has
# not got yet, and none on a replica. When a machine leaves the list, its slot goes.
# (An exec, since tend's postgres provider has no type for a slot. It is one for all
# slots, without an undo: tend would run that before exec.role has looked.)
exec "slots" {
  user         = "postgres"
  command      = file("slots.sh")
  env          = { SLOTS = local.slots }
  unless       = "test \"$(psql -Atc \"select string_agg(slot_name, ' ' order by slot_name) from pg_replication_slots\")\" = '${local.slots}'"
  irreversible = true
  depends_on   = [systemd_service.postgresql, postgres_role.replicator, exec.role]
}
