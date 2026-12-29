# The node's metrics for Prometheus, on the mesh address only.

# An upgrade is an edit of the version and the checksum.
module "node_exporter" {
  source     = "../modules/release"
  repository = "prometheus/node_exporter"
  version    = "1.13.1"
  sha256     = "5c00c5234f1ee45900b25539a5a0ab82146a098c15c16a4ec3bc855b597a6477"
}

# Unlike the other services, this one does not use DynamicUser: that shows a service a
# read-only / with extra mounts, and node_exporter would report those.
user "node_exporter" {
  name   = "node_exporter"
  system = true
  home   = "/nonexistent"
  shell  = "/usr/sbin/nologin"
}

systemd_service "node_exporter" {
  name         = "node_exporter"
  unit_file    = <<-EOT
    [Unit]
    Description=Prometheus exporter for the node

    [Service]
    ExecStart=${module.node_exporter.path}/node_exporter --web.listen-address=${var.mesh_ip}:9100
    User=${user.node_exporter.name}
    Restart=on-failure

    [Install]
    WantedBy=multi-user.target
  EOT
  restarted_by = module.node_exporter
  depends_on   = sysctl.nonlocal_bind
}
