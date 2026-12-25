# PostgreSQL's metrics for Prometheus, on the mesh address only.

locals {
  # An upgrade is an edit of both. The checksum is in the release's sha256sums.txt.
  postgres_exporter = {
    version = "0.21.1"
    sha256  = "02f316da4e9e409749d6f3b25102d3561cb408023110f3653f6514548926ff0c"
  }
}

# The version is in the path too: tend looks at the content alone, so without it a new
# version with the old checksum would change nothing, and say nothing.
download "postgres_exporter" {
  url    = "https://github.com/prometheus-community/postgres_exporter/releases/download/v${local.postgres_exporter.version}/postgres_exporter-${local.postgres_exporter.version}.linux-amd64.tar.gz"
  path   = "/var/cache/postgres_exporter-${local.postgres_exporter.version}.tar.gz"
  sha256 = local.postgres_exporter.sha256
}

archive "postgres_exporter" {
  path             = "/opt/postgres_exporter"
  source           = download.postgres_exporter.path
  sha256           = download.postgres_exporter.sha256
  strip_components = 1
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
    ExecStart=${archive.postgres_exporter.path}/postgres_exporter --web.listen-address=${var.mesh_ip}:9187
    Environment="DATA_SOURCE_NAME=host=/run/postgresql dbname=postgres"
    User=${postgres_role.exporter.name}
    DynamicUser=yes
    Restart=on-failure

    [Install]
    WantedBy=multi-user.target
  EOT
  restarted_by = archive.postgres_exporter
  depends_on   = sysctl.nonlocal_bind
}
