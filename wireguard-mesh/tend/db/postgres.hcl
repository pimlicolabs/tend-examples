# PostgreSQL on the mesh address, with one database for the test.

provider "postgres" {
  source  = "github.com/pimlicolabs/tend-providers/postgres"
  version = "0.1.0"
  sha256  = "e6e02b7cc1032803a8ead98b1d848a804ca45e066289021ede6fbaeac0297fcb"
}

apt_package "postgresql" {
  name = "postgresql-16"
}

file "pg_conf" {
  path       = "/etc/postgresql/16/main/conf.d/mesh.conf"
  content    = "listen_addresses = 'localhost,${var.mesh_ip}'\n"
  depends_on = apt_package.postgresql
}

# No password: WireGuard has already proved who a mesh address belongs to.
file_block "pg_hba" {
  path       = "/etc/postgresql/16/main/pg_hba.conf"
  content    = "host mesh mesh 10.77.0.0/24 trust\n"
  depends_on = apt_package.postgresql
}

# The package starts the server before the two files above are in place. tend
# restarts it in that same apply, since it changed a file for it.
systemd_service "postgresql" {
  name         = "postgresql@16-main"
  running      = true
  restarted_by = file.pg_conf      # listen_addresses needs a restart
  reloaded_by  = file_block.pg_hba # pg_hba.conf is read on a reload
  depends_on   = sysctl.nonlocal_bind
}

postgres_role "mesh" {
  name       = "mesh"
  depends_on = systemd_service.postgresql
}

postgres_database "mesh" {
  name  = "mesh"
  owner = postgres_role.mesh.name
}
