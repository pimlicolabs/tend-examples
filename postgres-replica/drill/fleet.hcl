# The machine of the restore drill: the packages and the bucket as on the database
# machines, but with a key that can only read, and the latest backup as its data.

host "pg-drill" {
  config = ["../tend/base", "../tend/restore"]
  vars = {
    backups    = jsondecode(file("../postgres.json")).backups
    backup_key = { for k, v in jsondecode(file("../secrets/backup-read.json")) : k => sensitive(v) }
  }
  ssh_options = ["-F", "ssh_config"]
}
