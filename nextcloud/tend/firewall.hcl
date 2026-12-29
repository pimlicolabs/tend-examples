# The host's own firewall. The cloud firewall in machines.tf has the same ports.

firewall_port "open" {
  for_each   = toset(["22", "80", "443"])
  port       = each.key
  depends_on = apt_package.all
}

firewall "host" {
  depends_on = firewall_port.open
}
