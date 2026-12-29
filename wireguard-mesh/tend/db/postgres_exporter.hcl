# PostgreSQL's metrics for Prometheus, on the mesh address only.

# An upgrade is an edit of the version and the checksum.
module "postgres_exporter" {
  source     = "../modules/release"
  repository = "prometheus-community/postgres_exporter"
  version    = "0.21.1"
  sha256     = "02f316da4e9e409749d6f3b25102d3561cb408023110f3653f6514548926ff0c"
}

# No password: over the local socket PostgreSQL lets a system user in as the role
# of the same name, and the service below runs as that user.
postgres_role "exporter" {
  name       = "postgres_exporter"
  member_of  = ["pg_monitor"] # PostgreSQL's own role for reading statistics
  depends_on = systemd_service.postgresql
}

systemd_service "postgres_exporter" {
  name         = "postgres_exporter"
  unit_file    = <<-EOT
    [Unit]
    Description=Prometheus exporter for PostgreSQL

    [Service]
    ExecStart=${module.postgres_exporter.path}/postgres_exporter --web.listen-address=${var.mesh_ip}:9187
    Environment="DATA_SOURCE_NAME=host=/run/postgresql dbname=postgres"
    User=${postgres_role.exporter.name}
    DynamicUser=yes
    Restart=on-failure

    [Install]
    WantedBy=multi-user.target
  EOT
  restarted_by = module.postgres_exporter
  depends_on   = sysctl.nonlocal_bind
}
