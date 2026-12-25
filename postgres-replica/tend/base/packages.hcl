# PostgreSQL 17 and pgBackRest, from the PostgreSQL project's own repository. It
# keeps only the last few minor versions, so none is pinned here.

apt_repository "pgdg" {
  name  = "pgdg"
  url   = "https://apt.postgresql.org/pub/repos/apt"
  suite = "${host.os.codename}-pgdg"
  key   = file("pgdg.asc") # https://www.postgresql.org/media/keys/ACCC4CF8.asc
}

# Without this, the package makes and starts an empty cluster. Here each machine
# gets its data in another way: a new cluster, a copy of the primary or a backup.
directory "createcluster" {
  path = "/etc/postgresql-common/createcluster.d"
}

file "createcluster" {
  path    = "${directory.createcluster.path}/no-main.conf"
  content = "create_main_cluster = false\n"
}

apt_package "postgres" {
  for_each   = toset(["postgresql-17", "pgbackrest"])
  name       = each.key
  depends_on = [apt_repository.pgdg, file.createcluster]
}
