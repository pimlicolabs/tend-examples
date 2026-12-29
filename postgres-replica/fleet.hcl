# What runs where. The machines, their addresses and which one is the primary are
# in postgres.json, which Terraform writes from terraform/machines.auto.tfvars.

locals {
  pg = jsondecode(file("postgres.json"))
}

group "all" {
  config = ["./tend/base", "./tend/db"]
  vars = {
    backups    = local.pg.backups
    backup_key = sensitive(jsondecode(file("secrets/backup-write.json")))
    vpc_cidr   = local.pg.vpc_cidr
    primary_ip = local.pg.machines[local.pg.primary].private_ip
  }
  ssh_options = ["-F", "ssh_config"]
}

# No config of their own: the one in tend/db asks which of the two its host is in.
group "primary" {}
group "replica" {}

hosts {
  for_each = local.pg.machines # the key is the host's name
  groups   = [each.key == local.pg.primary ? "primary" : "replica"]
  vars     = { private_ip = each.value.private_ip }
}
