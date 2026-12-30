# The server itself, the same on the primary and on a replica, but for where the
# data comes from.

variable "primary_ip" { type = string }
variable "private_ip" { type = string }
variable "vpc_cidr" { type = string }

locals {
  data       = "/var/lib/postgresql/17/main"
  etc        = "/etc/postgresql/17/main"
  is_primary = contains(fleet.host.groups, "primary")
  role       = local.is_primary ? "primary" : "replica"
  slot       = replace(fleet.host.name, "-", "_") # a slot's name can't have "-"

  password = { for role in ["app", "replicator"] : role => sensitive(trimspace(file("../../secrets/${role}.password"))) }

  # PostgreSQL reads a new file as if it were all there is, and starts nothing. So a mistake
  # in the name or the value of a setting stops the apply, and the old file stays.
  check_conf = "/usr/lib/postgresql/17/bin/postgres -C config_file -D ${local.data} --config-file=%s"
}

# tend does not promote or demote a server, so an apply stops here when the list
# says one thing and the server is another. What follows waits for this, by way of
# exec.cluster. (An exec, since no type of tend only checks something. The check is its
# command too, which then fails with the same words.)
exec "role" {
  unless       = file("role.sh")
  command      = file("role.sh")
  env          = { ROLE = local.role, DATA = local.data }
  irreversible = true
}

# The role replicator's password, for pg_basebackup and for a replica's
# connection to the primary. It is read for every new connection.
file "pgpass" {
  path       = "/var/lib/postgresql/.pgpass"
  content    = "*:*:*:replicator:${local.password.replicator}\n"
  owner      = "postgres"
  mode       = "0600"
  depends_on = [apt_package.postgres, exec.role]
}

# An exec, since no type makes a cluster.
exec "cluster" {
  command      = file("cluster.sh")
  env          = { ROLE = local.role }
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
  validate   = local.check_conf
  depends_on = exec.cluster
}

file "reload_conf" {
  path = "${local.etc}/conf.d/reload.conf"
  content = templatefile("reload.conf.tmpl", {
    primary_ip = local.is_primary ? "" : var.primary_ip
    slot       = local.slot
  })
  validate   = local.check_conf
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
  running      = true
  restarted_by = file.restart_conf
  reloaded_by  = [file.reload_conf, file_block.pg_hba]
  depends_on   = [exec.clone, sysctl.nonlocal_bind]
}
