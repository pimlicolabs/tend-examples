# The machine that runs Nextcloud. Its address, the apps and the users are in
# nextcloud.json, which Terraform writes from terraform/cloud.auto.tfvars.

locals {
  cloud = jsondecode(file("nextcloud.json"))
}

group "all" {
  config = ["./tend/cloud"]
  vars = {
    apps  = local.cloud.apps
    users = local.cloud.users
  }
}

host "cloud" {
  vars = {
    domain  = local.cloud.domain
    volume  = local.cloud.volume
    restore = false
  }
  ssh_options = ["-F", "ssh_config"]
}

# The second machine that ./restore-drill makes, while there is one. It starts from the
# latest backup and makes none.
hosts {
  for_each = { for path in fileset(".", "drill.json") : "drill" => jsondecode(file(path)) }
  vars = {
    domain  = each.value.domain
    volume  = each.value.volume
    restore = true
  }
  ssh_options = ["-F", "drill.ssh_config"]
}
