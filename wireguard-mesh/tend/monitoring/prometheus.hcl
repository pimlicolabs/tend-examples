# Prometheus, on the mesh address only. It scrapes every node of the fleet.

# An upgrade is an edit of the version and the checksum.
module "prometheus" {
  source     = "../modules/release"
  repository = "prometheus/prometheus"
  version    = "3.17.0"
  sha256     = "9a73a05033c76ccec9dba2285eabdd897d347186908fa79417356f915fdb9427"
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
  validate = "${module.prometheus.path}/promtool check config %s"
}

# The data is in /var/lib/prometheus, which systemd makes for the service
# (StateDirectory). It stays when this node leaves the group "monitoring".
systemd_service "prometheus" {
  name         = "prometheus"
  unit_file    = <<-EOT
    [Unit]
    Description=Prometheus

    [Service]
    ExecStart=${module.prometheus.path}/prometheus --config.file=${directory.prometheus.path}/prometheus.yml --storage.tsdb.path=/var/lib/prometheus --web.listen-address=${var.mesh_ip}:9090
    ExecReload=/bin/kill -HUP $MAINPID
    DynamicUser=yes
    StateDirectory=prometheus
    Restart=on-failure

    [Install]
    WantedBy=multi-user.target
  EOT
  reloaded_by  = file.prometheus
  restarted_by = module.prometheus
  depends_on   = sysctl.nonlocal_bind
}
