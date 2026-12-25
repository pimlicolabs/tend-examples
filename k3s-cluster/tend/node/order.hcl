# tend has no order between hosts, and does not ask if a service is well before it
# goes on to the next one. These two commands do that: they only look and wait.

file "k3s_node" {
  path = "/usr/local/sbin/k3s-node"
  mode = "0755"
  content = templatefile("k3s-node.sh.tmpl", {
    name          = fleet.host.name
    first         = var.first
    first_server  = fleet.hosts[local.first].vars.private_ip
    other_servers = [for name, server in fleet.groups.servers : server.vars.private_ip if name != fleet.host.name]
  })
}

# Before k3s starts for the first time.
exec "may_join" {
  unless       = "k3s-node may-join"
  command      = "k3s-node may-join --wait"
  irreversible = true
  depends_on   = file.k3s_node
}

# After every start and restart that tend does. When the node does not come back, the
# apply fails here, and with --parallel 1 tend does not go on to the next node.
exec "ready" {
  unless       = "k3s-node ready"
  command      = "k3s-node ready --wait"
  triggered_by = systemd_service.k3s
  irreversible = true
  depends_on   = file.k3s_node
}
