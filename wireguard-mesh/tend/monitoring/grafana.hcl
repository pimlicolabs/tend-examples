# Grafana, on the mesh address only, with Prometheus as its data source and one
# dashboard. What it gets from here is read-only in its web interface.

apt_repository "grafana" {
  name  = "grafana"
  url   = "https://apt.grafana.com"
  suite = "stable"
  key   = file("grafana.asc")
}

apt_package "grafana" {
  name       = "grafana"
  version    = "13.4.1" # an upgrade is an edit here; the package restarts Grafana
  depends_on = apt_repository.grafana
}

# The package gives all of /etc/grafana to root:grafana, with 0640 for files, and
# does it again at every upgrade: the files here have the same.
file "grafana_ini" {
  path       = "/etc/grafana/grafana.ini"
  content    = <<-EOT
    [server]
    http_addr = ${var.mesh_ip}

    [paths]
    data = /var/lib/grafana

    [security]
    # Read when Grafana makes its database, and never again.
    admin_password = $__file{/etc/grafana/admin_password}

    [dashboards]
    default_home_dashboard_path = /etc/grafana/dashboards/nodes.json

    [analytics]
    reporting_enabled = false
    check_for_updates = false
    check_for_plugin_updates = false

    [plugins]
    # Else it downloads a set of plugins at its first start.
    preinstall_disabled = true
    # Data sources that nobody uses here. Each would run as a process of its own, all
    # together 230 MB.
    disable_plugins = cloudwatch,elasticsearch,grafana-azure-monitor-datasource,grafana-postgresql-datasource,grafana-pyroscope-datasource,influxdb,jaeger,loki,mssql,mysql,opentsdb,stackdriver,tempo,zipkin
  EOT
  group      = "grafana"
  mode       = "0640"
  depends_on = apt_package.grafana
}

file "grafana_datasource" {
  path       = "/etc/grafana/provisioning/datasources/prometheus.yaml"
  content    = <<-EOT
    apiVersion: 1
    datasources:
      - name: Prometheus
        uid: prometheus
        type: prometheus
        url: http://${var.mesh_ip}:9090
        isDefault: true
  EOT
  group      = "grafana"
  mode       = "0640"
  depends_on = apt_package.grafana
}

file "grafana_dashboards" {
  path       = "/etc/grafana/provisioning/dashboards/files.yaml"
  content    = <<-EOT
    apiVersion: 1
    providers:
      - name: files
        options: { path: ${directory.dashboards.path} }
  EOT
  group      = "grafana"
  mode       = "0640"
  depends_on = apt_package.grafana
}

directory "dashboards" {
  path       = "/etc/grafana/dashboards"
  group      = "grafana"
  depends_on = apt_package.grafana
}

# Grafana sees a changed dashboard by itself within seconds.
file "dashboard" {
  path    = "${directory.dashboards.path}/nodes.json"
  content = file("nodes.json")
  group   = "grafana"
  mode    = "0640"
}

systemd_service "grafana" {
  name         = "grafana-server"
  running      = true
  restarted_by = [file.grafana_ini, file.grafana_datasource, file.grafana_dashboards]
  depends_on   = [sysctl.nonlocal_bind, file.dashboard, file.grafana_password]
}

file "grafana_password" {
  path       = "/etc/grafana/admin_password"
  content    = sensitive(trimspace(file("../../secrets/grafana-admin")))
  group      = "grafana"
  mode       = "0640"
  depends_on = apt_package.grafana
}

locals {
  # The service counts as started while Grafana still makes or upgrades its database,
  # for some ten seconds. Nothing else may touch the database then.
  grafana_answers = "curl -sf -m 5 -o /dev/null --retry 60 --retry-delay 1 --retry-connrefused http://${var.mesh_ip}:3000/api/health"
}

# No type of tend sets a password inside Grafana. "unless" logs in with the one in
# the file, so this also puts back a password that was changed in the web interface.
exec "grafana_password" {
  command      = <<-EOT
    ${local.grafana_answers} &&
      grafana cli --config /etc/grafana/grafana.ini admin reset-admin-password --password-from-stdin < /etc/grafana/admin_password
  EOT
  unless       = <<-EOT
    systemctl -q is-active grafana-server && ${local.grafana_answers} &&
      printf 'user = "admin:%s"' "$(cat /etc/grafana/admin_password)" |
      curl -sf -m 10 -o /dev/null -K - http://${var.mesh_ip}:3000/api/user
  EOT
  user         = "grafana"
  irreversible = true
  triggered_by = file.grafana_password
  depends_on   = systemd_service.grafana
}
