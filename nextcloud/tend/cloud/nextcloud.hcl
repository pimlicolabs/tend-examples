# Nextcloud itself: its code, its settings, the installation and the upgrades. An
# exec here is for what only Nextcloud's own command, occ, can do.

locals {
  # An upgrade is an edit of these two lines, by one major version at most. The
  # checksum: https://download.nextcloud.com/server/releases/nextcloud-<version>.zip.sha256
  nextcloud = {
    version = "34.0.7"
    sha256  = "cf3427696ab1af0e6cd607435ccd953e25ca3842c55430fc8490d28a37cb10cd"
  }

  # Nextcloud writes into config.php that it is installed, and at the end of an
  # upgrade which version it has.
  is_installed = "grep -qs \"'installed' => true\" /etc/nextcloud/config.php"
  is_upgraded  = "grep -qs \"'version' => '${local.nextcloud.version}[.]\" /etc/nextcloud/config.php"
}

variable "restore" {
  description = "Start from the latest backup and not from an empty Nextcloud. It matters on a machine without one."
  type        = bool
}

# By hand: ssh -F ssh_config cloud occ status
file "occ" {
  path    = "/usr/local/bin/occ"
  mode    = "0755"
  content = <<-EOT
    #!/bin/sh
    # Made by tend. Nextcloud's command, as the user that Nextcloud runs as.
    if [ "$(id -u)" = 0 ]; then
      exec runuser -u www-data -- php /var/www/nextcloud/occ "$@"
    fi
    exec php /var/www/nextcloud/occ "$@"
  EOT
}

# The zip unpacks several times faster than the tar.bz2.
download "nextcloud" {
  url    = "https://download.nextcloud.com/server/releases/nextcloud-${local.nextcloud.version}.zip"
  path   = "/var/cache/nextcloud.zip"
  sha256 = local.nextcloud.sha256
}

# An upgrade, step 1, before the new code comes: maintenance mode, which stays on
# until step 2, and a backup.
exec "upgrade_begin" {
  unless       = "! ${local.is_installed} || ${local.is_upgraded} || grep -qsxF ${local.nextcloud.version} /var/lib/nextcloud-upgrading"
  command      = file("upgrade-begin.sh")
  env          = { VERSION = local.nextcloud.version }
  irreversible = true
  depends_on   = [download.nextcloud, file.occ, file.backup]
}

# The code belongs to root: PHP can't change it, and tend sees if somebody did.
archive "nextcloud" {
  path             = "/var/www/nextcloud"
  source           = download.nextcloud.path
  sha256           = download.nextcloud.sha256
  strip_components = 1
  depends_on       = exec.upgrade_begin
}

# Nextcloud writes its config, so that is not among the code.
directory "config" {
  path       = "/etc/nextcloud"
  owner      = "www-data"
  group      = "www-data"
  mode       = "0750"
  depends_on = apt_package.all

  lifecycle { on_remove = "forget" } # config.php has the keys to what is encrypted
}

symlink "config" {
  path   = "${archive.nextcloud.path}/config"
  target = directory.config.path
}

file "settings" {
  path = "${directory.config.path}/tend.config.php"
  content = templatefile("settings.config.php.tmpl", {
    domain = var.domain
    root   = archive.nextcloud.path
    data   = directory.data.path
  })
  group    = "www-data"
  mode     = "0640"
  validate = "php --syntax-check %s"
}

# Without an administrator: that is a user like the others, in users.hcl. CAN_INSTALL
# is what allows an installation, and Nextcloud deletes it afterwards.
exec "install" {
  unless       = local.is_installed
  command      = var.restore ? "nextcloud-restore" : <<-EOT
    set -e
    nextcloud-backup --none || {
      echo 'The bucket holds backups of an earlier Nextcloud, or does not answer. To restore: see the README.' >&2
      exit 1
    }
    install -o www-data /dev/null ${directory.config.path}/CAN_INSTALL
    occ maintenance:install --no-interaction --disable-admin-user --data-dir ${directory.data.path} \
      --database pgsql --database-host /run/postgresql --database-name ${postgres_database.nextcloud.name} \
      --database-user ${postgres_role.nextcloud.name} --database-pass ''
  EOT
  irreversible = true
  depends_on = [
    file.occ, file.backup, file.restore, symlink.config, file.settings, archive.app,
    file.php_ini, systemd_service.redis, user.www_data,
  ]
}

# An upgrade, step 2, when the new code is there: that of Nextcloud or of an app, also after
# an older backup was restored. The site is away until this is done. If it fails, it stays
# away, and the next apply tries again.
exec "upgrade" {
  unless       = "! occ status --output json | grep -q '\"needsDbUpgrade\":true'"
  command      = "occ upgrade --no-interaction && occ maintenance:mode --off && rm -f /var/lib/nextcloud-upgrading"
  triggered_by = [archive.nextcloud, archive.app]
  irreversible = true
  depends_on   = [exec.install, systemd_service.php]
}

# What Nextcloud leaves to the administrator after an installation or an upgrade, since
# it can take long with much data. The site is up except for the last line, which turns
# maintenance mode on for itself.
exec "database" {
  unless       = "true" # so it runs only for what triggers it
  command      = <<-EOT
    set -e
    occ db:add-missing-columns
    occ db:add-missing-indices
    occ db:add-missing-primary-keys
    occ maintenance:repair --include-expensive
  EOT
  triggered_by = [exec.install, exec.upgrade]
  irreversible = true
  depends_on   = exec.apps
}

# Whenever Nextcloud writes config.php, it copies every setting of the file above into
# it. So one that leaves that file would stay, and so would one that was set by hand.
# This deletes both from config.php.
file "stray_settings" {
  path    = "/usr/local/lib/nextcloud-stray-settings.php"
  content = file("stray-settings.php")
}

exec "stray_settings" {
  unless       = "! php ${file.stray_settings.path} | grep -q ."
  command      = "php ${file.stray_settings.path} | xargs --no-run-if-empty -n 1 occ config:system:delete"
  triggered_by = file.settings
  irreversible = true
  depends_on   = exec.upgrade
}

# The background jobs, as the manual has them. ExecCondition leaves them out during
# maintenance.
systemd_service "cron" {
  name      = "nextcloud-cron.service"
  enabled   = false # the timer starts it
  running   = false
  unit_file = <<-EOT
    [Unit]
    Description=Nextcloud's background jobs

    [Service]
    User=www-data
    ExecCondition=/usr/local/bin/occ status --exit-code
    ExecStart=/usr/bin/php -f ${archive.nextcloud.path}/cron.php
    KillMode=process
  EOT

  lifecycle { ignore_changes = ["running"] }
}

systemd_service "cron_timer" {
  name       = "nextcloud-cron.timer"
  unit_file  = <<-EOT
    [Unit]
    Description=Nextcloud's background jobs, every 5 minutes

    [Timer]
    OnBootSec=5min
    OnUnitActiveSec=5min

    [Install]
    WantedBy=timers.target
  EOT
  depends_on = [systemd_service.cron, exec.upgrade]
}
