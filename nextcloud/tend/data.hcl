# What Nextcloud keeps its data in: the volume for files, PostgreSQL, and Redis for
# locks and as a cache. All of it is reached through sockets, so nothing of it
# listens on the network and nothing of it needs a password.

provider "postgres" {
  source  = "github.com/pimlicolabs/tend-providers/postgres"
  version = "0.1.0"
  sha256  = "e6e02b7cc1032803a8ead98b1d848a804ca45e066289021ede6fbaeac0297fcb"
}

# DigitalOcean mounts a new volume by itself, at /mnt/<its name>. Here it gets a place
# that is the same on every machine.
variable "volume" { type = string }

systemd_service "do_mount" {
  name    = "mnt-${replace(var.volume, "-", "_")}.mount"
  enabled = false
  running = false
}

# nofail: without the volume the machine still boots, and ssh works. Nextcloud then
# stops with an error, since a file that marks its data directory is missing.
mount "data" {
  path    = "/srv/nextcloud"
  source  = "LABEL=nextcloud"
  fstype  = "ext4"
  options = ["noatime", "nofail"]
  passno  = 2

  depends_on = systemd_service.do_mount
}

directory "data" {
  path       = "/srv/nextcloud/data"
  owner      = "www-data"
  group      = "www-data"
  mode       = "0750"
  depends_on = mount.data

  lifecycle { on_remove = "forget" } # the users' files
}

systemd_service "postgresql" {
  name       = "postgresql@16-main"
  running    = true
  depends_on = apt_package.all
}

# PostgreSQL lets a system user in as the role of the same name, and PHP runs as
# www-data.
postgres_role "nextcloud" {
  name       = "www-data"
  depends_on = systemd_service.postgresql
}

postgres_database "nextcloud" {
  name     = "nextcloud"
  owner    = postgres_role.nextcloud.name
  encoding = "UTF8"
  locale   = "C.UTF-8"
}

# At the end of the package's file, where it wins over what is above it.
file_block "redis" {
  path       = "/etc/redis/redis.conf"
  content    = <<-EOT
    port 0
    unixsocket /run/redis/redis.sock
    unixsocketperm 770
  EOT
  depends_on = apt_package.all
}

systemd_service "redis" {
  name         = "redis-server"
  running      = true
  restarted_by = file_block.redis
}

# For Redis' socket.
user "www_data" {
  name       = "www-data"
  groups     = ["redis"]
  depends_on = apt_package.all
}
