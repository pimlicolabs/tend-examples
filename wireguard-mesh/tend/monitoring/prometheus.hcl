# Prometheus, on the mesh address only. It scrapes every node of the fleet.

locals {
  # An upgrade is an edit of both. The checksum is in the release's sha256sums.txt.
  prometheus = {
    version = "3.17.0"
    sha256  = "9a73a05033c76ccec9dba2285eabdd897d347186908fa79417356f915fdb9427"
  }
}

# The version is in the path too: tend looks at the content alone, so without it a new
# version with the old checksum would change nothing, and say nothing.
download "prometheus" {
  url    = "https://github.com/prometheus/prometheus/releases/download/v${local.prometheus.version}/prometheus-${local.prometheus.version}.linux-amd64.tar.gz"
  path   = "/var/cache/prometheus-${local.prometheus.version}.tar.gz"
  sha256 = local.prometheus.sha256
}

archive "prometheus" {
  path             = "/opt/prometheus"
  source           = download.prometheus.path
  sha256           = download.prometheus.sha256
  strip_components = 1
}

directory "prometheus" {
  path = "/etc/prometheus"
}

file "prometheus" {
  path = "${directory.prometheus.path}/prometheus.yml"
  content = templatefile("prometheus.yml.tmpl", {
    nodes      = fleet.hosts
    databases  = fleet.groups.db
    monitoring = fleet.groups.monitoring
  })
  validate = "${archive.prometheus.path}/promtool check config %s"
}

# The data is in /var/lib/prometheus, which systemd makes for the service
# (StateDirectory). It stays when this node leaves the group "monitoring".
systemd_service "prometheus" {
  name         = "prometheus"
  unit_file    = <<-EOT
    [Unit]
    Description=Prometheus

    [Service]
    ExecStart=${archive.prometheus.path}/prometheus --config.file=${directory.prometheus.path}/prometheus.yml --storage.tsdb.path=/var/lib/prometheus --web.listen-address=${var.mesh_ip}:9090
    ExecReload=/bin/kill -HUP $MAINPID
    DynamicUser=yes
    StateDirectory=prometheus
    Restart=on-failure

    [Install]
    WantedBy=multi-user.target
  EOT
  reloaded_by  = file.prometheus
  restarted_by = archive.prometheus
  depends_on   = sysctl.nonlocal_bind
}
