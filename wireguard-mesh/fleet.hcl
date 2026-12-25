# What runs where in the mesh. The machines, their addresses and their keys are
# in mesh.json, which Terraform writes from nodes.auto.tfvars.

locals {
  mesh = jsondecode(file("mesh.json"))
}

# Every node: WireGuard, the names of the others, the HTTP page.
group "all" {
  config      = ["./tend/base"]
  vars        = { clients = local.mesh.clients }
  ssh_options = ["-F", "ssh_config"]
}

# Nodes with groups = ["db"]: PostgreSQL.
group "db" {
  config = ["./tend/db"]
}

hosts {
  for_each = local.mesh.nodes # the key is the host's name
  groups   = each.value.groups
  vars = {
    endpoint   = "${each.value.ip}:51820"
    mesh_ip    = each.value.mesh_ip
    public_key = each.value.public_key
  }
}
