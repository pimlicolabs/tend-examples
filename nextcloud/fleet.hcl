# The machine that runs Nextcloud. Its address, the apps and the users are in
# nextcloud.json, which Terraform writes from cloud.auto.tfvars.

locals {
  cloud = jsondecode(file("nextcloud.json"))
}

group "all" {
  config = ["./tend/cloud"]
  vars = {
    apps  = local.cloud.apps
    users = local.cloud.users
  }
  ssh_options = ["-F", "ssh_config"]
}

# "cloud", and during ./restore-drill also "drill", which starts from the latest
# backup and makes none.
hosts {
  for_each = local.cloud.machines
  vars = {
    domain  = each.value.domain
    volume  = each.value.volume
    restore = each.key == "drill"
  }
}
