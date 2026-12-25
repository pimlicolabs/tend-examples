# The fleet file of ./restore-drill: one machine, with the packages and the bucket as
# on the database machines, but a key that can only read, and the latest backup as its
# data.

host "pg-drill" {
  config = ["./base", "./restore"]
  vars = {
    backups    = jsondecode(file("../postgres.json")).backups
    backup_key = { for k, v in jsondecode(file("../secrets/backup-read.json")) : k => sensitive(v) }
  }
  # tend runs ssh in this directory, and the file names known_hosts without one.
  ssh_options = ["-F", "../ssh_config.drill", "-o", "UserKnownHostsFile=../known_hosts"]
}
