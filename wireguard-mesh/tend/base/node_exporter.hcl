# The node's metrics for Prometheus, on the mesh address only.

locals {
  # An upgrade is an edit here. The checksum is in the release's sha256sums.txt.
  node_exporter = {
    version = "1.13.0"
    sha256  = "f6a6c72ee04fd6537efede3900ea45385eeade513c99de60d607d4b1611f8e6e"
  }
}

download "node_exporter" {
  url    = "https://github.com/prometheus/node_exporter/releases/download/v${local.node_exporter.version}/node_exporter-${local.node_exporter.version}.linux-amd64.tar.gz"
  path   = "/var/cache/node_exporter.tar.gz"
  sha256 = local.node_exporter.sha256
}

archive "node_exporter" {
  path             = "/opt/node_exporter"
  source           = download.node_exporter.path
  sha256           = download.node_exporter.sha256
  strip_components = 1
}

# Not DynamicUser, as the other services have: that shows the service a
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
