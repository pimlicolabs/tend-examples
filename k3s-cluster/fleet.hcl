# What runs where in the cluster. The machines, their addresses and their roles are
# in cluster.json, which Terraform writes from
# terraform/nodes.auto.tfvars.

locals {
  nodes = jsondecode(file("cluster.json")).nodes
}

# Every node: k3s, as this release.
group "all" {
  config      = ["./tend/node"]
  ssh_options = ["-F", "ssh_config"]
  vars = {
    k3s_version = "v1.37.4+k3s1"
    # The line "k3s" of sha256sum-amd64.txt in that release on GitHub.
    k3s_sha256 = "ad6b0a993104a25431e33689048daa021c446e0dbe084da22ab3efe4cea65107"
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
