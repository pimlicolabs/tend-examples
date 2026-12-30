# A backup every night with restic, encrypted, to the bucket that terraform/backups.tf makes.

file "restic" {
  path    = "/etc/nextcloud-restic.env"
  content = sensitive(file("../secrets/restic-${fleet.host.name}.env"))
  mode    = "0600"
}

directory "dump" {
  path       = "/srv/nextcloud/dump"
  mode       = "0700"
  depends_on = mount.data
}

file "backup" {
  path       = "/usr/local/sbin/nextcloud-backup"
  content    = file("nextcloud-backup.sh")
  mode       = "0755"
  depends_on = [file.restic, directory.dump, apt_package.all]
}

file "restore" {
  path       = "/usr/local/sbin/nextcloud-restore"
  content    = file("nextcloud-restore.sh")
  mode       = "0755"
  depends_on = [file.restic, directory.dump, apt_package.all]
}

systemd_service "backup" {
  when      = !var.restore
  name      = "nextcloud-backup.service"
  enabled   = false # the timer starts it
  running   = false
  unit_file = <<-EOT
    [Unit]
    Description=Backup of Nextcloud
    Wants=network-online.target
    After=network-online.target

    [Service]
    Type=oneshot
    ExecStart=${file.backup.path}
  EOT

  # An apply does not stop a backup that is being made.
  lifecycle { ignore_changes = ["running"] }
}

systemd_service "backup_timer" {
  when       = !var.restore
  name       = "nextcloud-backup.timer"
  unit_file  = <<-EOT
    [Unit]
    Description=Backup of Nextcloud, every night

    [Timer]
    OnCalendar=*-*-* 00:30 UTC
    RandomizedDelaySec=15min
    Persistent=true

    [Install]
    WantedBy=timers.target
  EOT
  depends_on = [systemd_service.backup, exec.install]
}

# The first one, without waiting for the night.
exec "first_backup" {
  when         = !var.restore
  command      = "systemctl start nextcloud-backup.service"
  creates      = "${directory.dump.path}/nextcloud.pgdump"
  irreversible = true
  depends_on   = [systemd_service.backup, exec.user_access, systemd_service.nginx]
}
