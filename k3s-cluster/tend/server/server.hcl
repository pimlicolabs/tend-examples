# What the servers have beside what every node has, which is in ../node.

# These settings must be the same on every server. Traefik and the service load
# balancer stay out, to have room on small machines.
file "server_config" {
  path     = "${directory.config.path}/server.yaml"
  content  = <<-EOT
    disable:
      - traefik
      - servicelb
    etcd-snapshot-retention: 5
  EOT
  triggers = systemd_service.k3s.restart
}

# For "ssh server-1 kubectl get nodes".
symlink "kubectl" {
  path   = "/usr/local/bin/kubectl"
  target = download.k3s.path
}

# k3s applies what is in this directory, and makes it at its first start. This is a
# workload to see that the cluster works, and as far as tend goes into it.
file "web" {
  path       = "/var/lib/rancher/k3s/server/manifests/web.yaml"
  content    = file("web.yaml")
  mode       = "0600"
  depends_on = systemd_service.k3s
}
