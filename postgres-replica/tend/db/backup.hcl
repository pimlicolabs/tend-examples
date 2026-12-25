# Backups to the bucket: WAL all the time (archive_command), a full backup on
# Sundays and what changed since then on the other days. The timers are on every
# machine, but only the one that is the primary makes backups. So they go on after
# a promotion, also before tend has run again.

locals {
  backups = { full = "Sun *-*-* 02:00 UTC", diff = "Mon..Sat *-*-* 02:00 UTC" }
}

systemd_service "backup" {
  for_each   = local.backups
  name       = "pgbackrest-${each.key}.service"
  enabled    = false # the timer starts it
  running    = false
  unit_file  = <<-EOT
    [Unit]
    Description=pgBackRest: ${each.key} backup
    ConditionPathExists=!${local.data}/standby.signal

    [Service]
    Type=oneshot
    User=postgres
    ExecStart=/usr/bin/pgbackrest --stanza=main --type=${each.key} backup
  EOT
  depends_on = file.pgbackrest

  # An apply does not stop a backup that is being made.
  lifecycle { ignore_changes = ["running"] }
}

systemd_service "backup_timer" {
  for_each   = local.backups
  name       = "pgbackrest-${each.key}.timer"
  unit_file  = <<-EOT
    [Unit]
    Description=pgBackRest: ${each.key} backup

    [Timer]
    OnCalendar=${each.value}
    RandomizedDelaySec=10min
    Persistent=true

    [Install]
    WantedBy=timers.target
  EOT
  depends_on = systemd_service.backup
}

# The bucket's part for this cluster, and a first backup, without waiting for
# Sunday. (An exec, since no type of tend does this.)
exec "first_backup" {
  when         = local.is_primary
  user         = "postgres"
  command      = "pgbackrest --stanza=main stanza-create && pgbackrest --stanza=main --type=full backup"
  unless       = "pgbackrest --stanza=main info --output=json | grep -q '\"backup\":\\[{'"
  irreversible = true
  depends_on   = [exec.slots, file.pgbackrest, file.pgbackrest_key] # the replicas wait for the slots
}
