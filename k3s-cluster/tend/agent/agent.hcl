# What the agents have beside k3s itself.

file "config" {
  path       = "/etc/rancher/k3s/config.yaml"
  content    = <<-EOT
    token-file: ${file.token.path}
    node-ip: ${var.private_ip}
    flannel-iface: ${local.interface}
  EOT
  depends_on = directory.config
}
