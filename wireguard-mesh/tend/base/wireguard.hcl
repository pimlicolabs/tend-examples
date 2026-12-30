# The mesh: every node is a peer of every other node, and of every client.
# fleet.hosts is every host of fleet.hcl with its vars, and fleet.host is this one.

variable "mesh_ip" { type = string }
variable "public_key" { type = string } # read by the other nodes
variable "endpoint" { type = string }   # read by the other nodes
variable "clients" { type = map(object({ mesh_ip = string, public_key = string })) }

apt_package "wireguard" {
  name = "wireguard-tools"
}

# The key is sensitive, so tend shows nothing of this file. To see which peer a
# plan changes: tend plan --show-sensitive, on a terminal.
file "wg0" {
  path = "/etc/wireguard/wg0.conf"
  mode = "0600"
  content = templatefile("wg0.conf.tmpl", {
    mesh_ip     = var.mesh_ip
    private_key = sensitive(trimspace(file("../../secrets/${fleet.host.name}.key")))
    nodes       = { for name, host in fleet.hosts : name => host.vars if name != fleet.host.name }
    clients     = var.clients
  })
  depends_on = apt_package.wireguard
}

# The unit's reload is "wg syncconf": it adds and removes peers and leaves the
# interface and the other tunnels alone.
systemd_service "wg0" {
  name        = "wg-quick@wg0"
  running     = true
  reloaded_by = file.wg0
}

# mesh-2.mesh and so on. In a plan, these lines show which node comes or goes.
hosts_entry "node" {
  for_each = fleet.hosts
  address  = each.value.vars.mesh_ip
  names    = ["${each.key}.mesh"]
}

# Lets a service bind to the mesh address before wg0 is up, at boot for example.
sysctl "nonlocal_bind" {
  key   = "net.ipv4.ip_nonlocal_bind"
  value = 1
}
