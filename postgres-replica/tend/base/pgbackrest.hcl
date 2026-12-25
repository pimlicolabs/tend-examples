# How to reach the backups. The keys are in a file of their own, so that a plan
# can show the diff of this one.

variable "backups" { type = object({ bucket = string, endpoint = string, region = string }) }
variable "backup_key" { type = object({ id = string, secret = string }) } # sensitive values

file "pgbackrest" {
  path       = "/etc/pgbackrest.conf"
  content    = templatefile("pgbackrest.conf.tmpl", var.backups)
  depends_on = apt_package.postgres
}

directory "pgbackrest" {
  path       = "/etc/pgbackrest/conf.d" # pgBackRest reads *.conf in it too
  depends_on = apt_package.postgres
}

file "pgbackrest_key" {
  path    = "${directory.pgbackrest.path}/key.conf"
  content = <<-EOT
    [global]
    repo1-s3-key=${var.backup_key.id}
    repo1-s3-key-secret=${var.backup_key.secret}
  EOT
  owner   = "postgres"
  mode    = "0600"
}
