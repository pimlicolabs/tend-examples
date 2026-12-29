# tend has no order between hosts, and does not ask if a service is well before it
# goes on to the next one. No type does that, so these two commands do: they only look
# and wait.

file "k3s_node" {
  path    = "/usr/local/sbin/k3s-node"
  mode    = "0755"
  content = file("k3s-node.sh")
}

# Before k3s starts for the first time: the first server asks the others if there is a
# cluster already, and every other node waits for the first server.
exec "may_start" {
  unless       = "k3s-node may-start"
  command      = "k3s-node may-start --wait"
  env          = var.first ? { OTHERS = join(" ", local.other_ips) } : { JOIN = local.first_ip }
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
