# The node's metrics for Prometheus, on the mesh address only.

locals {
  # An upgrade is an edit of both. The checksum is in the release's sha256sums.txt.
  node_exporter = {
    version = "1.13.1"
    sha256  = "5c00c5234f1ee45900b25539a5a0ab82146a098c15c16a4ec3bc855b597a6477"
  }
}

# The version is in the path too: tend looks at the content alone, so without it a new
# version with the old checksum would change nothing, and say nothing.
download "node_exporter" {
  url    = "https://github.com/prometheus/node_exporter/releases/download/v${local.node_exporter.version}/node_exporter-${local.node_exporter.version}.linux-amd64.tar.gz"
  path   = "/var/cache/node_exporter-${local.node_exporter.version}.tar.gz"
  sha256 = local.node_exporter.sha256
}

archive "node_exporter" {
  path             = "/opt/node_exporter"
  source           = download.node_exporter.path
  sha256           = download.node_exporter.sha256
  strip_components = 1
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
    ExecStart=${archive.node_exporter.path}/node_exporter --web.listen-address=${var.mesh_ip}:9100
    User=${user.node_exporter.name}
    Restart=on-failure

    [Install]
    WantedBy=multi-user.target
  EOT
  restarted_by = archive.node_exporter
  depends_on   = sysctl.nonlocal_bind
}
