# k3s on every node, server or agent. What only the servers have is in ../server.

variable "k3s_version" { type = string }
variable "k3s_sha256" { type = string }
variable "role" { type = string }       # "server" or "agent"
variable "private_ip" { type = string } # read by the other nodes
variable "first" { type = bool }        # read by the other nodes

locals {
  first_ip  = [for server in fleet.groups.servers : server.vars.private_ip if server.vars.first][0]
  other_ips = [for server in fleet.groups.servers : server.vars.private_ip if !server.vars.first]

  # The interface of the VPC. By itself, flannel takes the public one, and sends what
  # pods say to each other over the internet in clear.
  interface = [for name, interface in host.interfaces : name if contains(interface.ipv4, var.private_ip)][0]
}

download "k3s" {
  url    = "https://github.com/k3s-io/k3s/releases/download/${replace(var.k3s_version, "+", "%2B")}/k3s"
  sha256 = var.k3s_sha256
  path   = "/usr/local/bin/k3s"
  mode   = "0755"
}

# k3s reads /etc/rancher/k3s/config.yaml, and then every file in this directory.
directory "config" {
  path = "/etc/rancher/k3s/config.yaml.d"
}

file "token" {
  path       = "/etc/rancher/k3s/token"
  content    = sensitive(file("../../secrets/token"))
  mode       = "0600"
  depends_on = directory.config
}

file "config" {
  path       = "/etc/rancher/k3s/config.yaml"
  content    = <<-EOT
    token-file: ${file.token.path}
    node-ip: ${var.private_ip}
    flannel-iface: ${local.interface}
  EOT
  depends_on = directory.config
}

# How this node gets into the cluster. A node that has joined knows the servers by
# itself, so this is a file of its own that restarts nothing: "first" can move to
# another server while the cluster runs.
file "join" {
  path    = "${directory.config.path}/join.yaml"
  content = var.first ? "cluster-init: true\n" : "server: https://${local.first_ip}:6443\n"
}

# The unit of k3s's install script. KillMode=process leaves the containers running
# while k3s restarts.
systemd_service "k3s" {
  name         = "k3s"
  unit_file    = <<-EOT
    [Unit]
    Description=k3s ${var.role}
    Wants=network-online.target
    After=network-online.target

    [Service]
    Type=${var.role == "server" ? "notify" : "exec"}
    ExecStartPre=-/sbin/modprobe br_netfilter
    ExecStartPre=-/sbin/modprobe overlay
    ExecStart=/usr/local/bin/k3s ${var.role}
    KillMode=process
    Delegate=yes
    LimitNOFILE=1048576
    LimitNPROC=infinity
    LimitCORE=infinity
    TasksMax=infinity
    TimeoutStartSec=0
    Restart=always
    RestartSec=5s

    [Install]
    WantedBy=multi-user.target
  EOT
  restarted_by = [download.k3s, file.config]
  depends_on   = [file.token, file.join, exec.may_start]
}
