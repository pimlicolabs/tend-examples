# The host's own firewall. The cloud firewall in machines.tf has the same ports.

firewall_port "open" {
  ports      = [22, 80, 443]
  depends_on = apt_package.all
}

firewall "host" {
  depends_on = firewall_port.open
}
