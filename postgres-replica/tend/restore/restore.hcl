# A server with the latest backup, and all WAL that was archived after it. It
# archives nothing itself. An exec each, since no type makes or restores a cluster.

exec "cluster" {
  command      = "pg_createcluster --encoding UTF8 --locale C.UTF-8 17 main"
  creates      = "/etc/postgresql/17/main/postgresql.conf"
  irreversible = true
  depends_on   = [apt_package.postgres, file.createcluster]
}

# Nobody reads from it before the restore is over. With hot_standby on, the replay
# would stop at any WAL from a time when the primary allowed more connections.
file "restore_conf" {
  path       = "/etc/postgresql/17/main/conf.d/restore.conf"
  content    = "hot_standby = off\n"
  depends_on = exec.cluster
}

# --delta replaces the new, empty cluster, which has never been started.
exec "restore" {
  user         = "postgres"
  command      = "test ! -e /var/lib/postgresql/17/main/postmaster.opts && pgbackrest --stanza=main --delta --archive-mode=off restore"
  unless       = "test -e /var/lib/postgresql/17/main/backup_label || test -e /var/lib/postgresql/17/main/postmaster.opts"
  irreversible = true
  depends_on   = [exec.cluster, file.pgbackrest, file.pgbackrest_key]
}

systemd_service "postgresql" {
  name       = "postgresql@17-main"
  running    = true
  depends_on = [exec.restore, file.restore_conf]
}
