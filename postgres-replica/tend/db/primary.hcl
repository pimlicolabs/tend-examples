# What only the primary makes. Replicas get all but the slots with the data, so
# when another machine becomes the primary, this one forgets it.

provider "postgres" {}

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

# One slot for each replica: the primary keeps the WAL that it has not got yet.
# When a replica leaves the list, its slot goes. (An exec, since tend's postgres
# provider has no type for a slot.)
exec "slot" {
  for_each   = local.is_primary ? { for name, h in fleet.groups.replica : replace(name, "-", "_") => name } : {}
  user       = "postgres"
  command    = "psql -v ON_ERROR_STOP=1 -c \"select pg_create_physical_replication_slot('${each.key}', true)\""
  unless     = "psql -Atc \"select 1 from pg_replication_slots where slot_name = '${each.key}'\" | grep -q 1"
  undo       = templatefile("drop-slot.sh.tmpl", { slot = each.key })
  depends_on = [systemd_service.postgresql, postgres_role.replicator, exec.role]
}
