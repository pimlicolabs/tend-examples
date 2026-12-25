# The server itself, the same on the primary and on a replica, but for where the
# data comes from.

variable "primary_ip" { type = string }
variable "private_ip" { type = string }
variable "vpc_cidr" { type = string }

locals {
  data       = "/var/lib/postgresql/17/main"
  etc        = "/etc/postgresql/17/main"
  is_primary = contains(fleet.host.groups, "primary")
  slot       = replace(fleet.host.name, "-", "_") # a slot's name can't have "-"
}

# tend does not promote or demote a server, so an apply stops here when the list
# says one thing and the server is another. standby.signal is what makes a server
# a replica. postmaster.opts is there once it has been started: a cluster without
# it is new and holds nothing. (An exec, since no type of tend checks something.)
exec "role" {
  unless       = local.is_primary ? "! test -e ${local.data}/standby.signal" : "test -e ${local.data}/standby.signal || ! test -e ${local.data}/postmaster.opts"
  command      = "echo '${fleet.host.name} is to be a ${local.is_primary ? "primary, but it is a replica" : "replica, but it is a primary"}. See \"Another primary\" in the README.' >&2; exit 1"
  irreversible = true
}

# The role replicator's password, for pg_basebackup and for a replica's
# connection to the primary. It is read for every new connection.
file "pgpass" {
  path       = "/var/lib/postgresql/.pgpass"
  content    = "*:*:*:replicator:${sensitive(trimspace(file("../../secrets/replicator.password")))}\n"
  owner      = "postgres"
  mode       = "0600"
  depends_on = [apt_package.postgres, exec.role]
}

# An exec, since no type makes a cluster. A bucket with backups means that there
# was a primary before: then a new, empty one is not what anybody wants.
exec "cluster" {
  command      = <<-EOT
    set -e
    ${local.is_primary ? "if runuser -u postgres -- pgbackrest --stanza=main info --output=json | grep -q '\"db\":\\[{'; then echo 'The bucket holds the backups of an earlier primary: promote a replica, or restore. See the README.' >&2; exit 1; fi" : ""}
    pg_createcluster --encoding UTF8 --locale C.UTF-8 17 main -- --data-checksums
  EOT
  creates      = "${local.etc}/postgresql.conf"
  irreversible = true
  depends_on   = [exec.role, file.pgbackrest, file.pgbackrest_key, file.createcluster]
}

# A replica starts as a copy of the primary. tend has no order between hosts, so
# this waits until the primary runs and has the slot, for 5 minutes at most.
exec "clone" {
  when         = !local.is_primary
  user         = "postgres"
  command      = file("clone.sh")
  env          = { PRIMARY = var.primary_ip, SLOT = local.slot, DATA = local.data }
  creates      = "${local.data}/standby.signal"
  irreversible = true
  depends_on   = [exec.cluster, file.pgpass]
}

file "restart_conf" {
  path = "${local.etc}/conf.d/restart.conf"
  content = templatefile("restart.conf.tmpl", {
    private_ip = var.private_ip
  })
  depends_on = exec.cluster
}

file "reload_conf" {
  path = "${local.etc}/conf.d/reload.conf"
  content = templatefile("reload.conf.tmpl", {
    primary_ip = local.is_primary ? "" : var.primary_ip
    slot       = local.slot
  })
  depends_on = exec.cluster
}

file_block "pg_hba" {
  path       = "${local.etc}/pg_hba.conf"
  content    = <<-EOT
    host app         app        ${var.vpc_cidr} scram-sha-256
    host replication replicator ${var.vpc_cidr} scram-sha-256
  EOT
  depends_on = exec.cluster
}

# At boot, PostgreSQL can be faster than the network. Without this it would then
# listen on localhost alone.
sysctl "nonlocal_bind" {
  key   = "net.ipv4.ip_nonlocal_bind"
  value = 1
}

systemd_service "postgresql" {
  name         = "postgresql@17-main"
  restarted_by = file.restart_conf
  reloaded_by  = [file.reload_conf, file_block.pg_hba]
  depends_on   = [exec.clone, sysctl.nonlocal_bind]
}
