# A test page on every node, on the mesh address only.

directory "www" {
  path = "/srv/mesh-http"
}

file "page" {
  path    = "${directory.www.path}/index.html"
  content = "hello from ${fleet.host.name}\n"
}

systemd_service "http" {
  name       = "mesh-http"
  unit_file  = <<-EOT
    [Unit]
    Description=Test page of the mesh

    [Service]
    ExecStart=/usr/bin/python3 -m http.server 8080 --bind ${var.mesh_ip} --directory ${directory.www.path}
    DynamicUser=yes
    Restart=on-failure

    [Install]
    WantedBy=multi-user.target
  EOT
  depends_on = [sysctl.nonlocal_bind, file.page]
}

# For ./verify, which asks PostgreSQL from every node.
apt_package "psql" {
  name = "postgresql-client"
}
