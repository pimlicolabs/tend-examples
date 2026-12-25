# tend has no order between hosts, and does not ask if a service is well before it
# goes on to the next one. No type does that, so these two commands do: they only look
# and wait.

file "k3s_node" {
  path    = "/usr/local/sbin/k3s-node"
  mode    = "0755"
  content = file("k3s-node.sh")
}

# Before k3s starts for the first time.
exec "may_start" {
  unless  = "k3s-node may-start"
  command = "k3s-node may-start --wait"
  env = {
    JOIN   = var.first ? "" : local.first_ip
    OTHERS = join(" ", [for name, server in fleet.groups.servers : server.vars.private_ip if name != fleet.host.name])
  }
  irreversible = true
  depends_on   = file.k3s_node
}

# After every start and restart that tend does. When the node does not come back, the
# apply fails here, and with --parallel 1 tend does not go on to the next node.
exec "ready" {
  unless       = "k3s-node ready"
  command      = "k3s-node ready --wait"
  env          = { RELEASE = var.k3s_version }
  triggered_by = systemd_service.k3s
  irreversible = true
  depends_on   = file.k3s_node
}
