# What runs where in the cluster. The machines, their addresses and their roles are
# in cluster.json, which Terraform writes from nodes.auto.tfvars.

locals {
  nodes = jsondecode(file("cluster.json")).nodes
}

# Every node: k3s, as this release.
group "all" {
  config      = ["./tend/node"]
  ssh_options = ["-F", "ssh_config"]
  vars = {
    k3s_version = "v1.37.3+k3s1"
    # The line "k3s" of sha256sum-amd64.txt in that release on GitHub.
    k3s_sha256 = "08ff1663d3e1aa392785c3d8928a33b296ccb6753037e00b490ce35a9810ec3c"
  }
}

group "servers" {
  config = ["./tend/server"]
  vars   = { role = "server" }
}

group "agents" {
  config = ["./tend/agent"]
  vars   = { role = "agent" }
}

# In this order, which --parallel 1 goes by: the server that starts the cluster,
# the other servers, the agents. Kubernetes wants its servers upgraded first too.
hosts {
  for_each = concat(
    [for name, node in local.nodes : name if node.first],
    [for name, node in local.nodes : name if node.role == "server" && !node.first],
    [for name, node in local.nodes : name if node.role == "agent"],
  )
  groups = ["${local.nodes[each.key].role}s"]
  vars = {
    private_ip = local.nodes[each.key].private_ip
    first      = local.nodes[each.key].first
  }
}
