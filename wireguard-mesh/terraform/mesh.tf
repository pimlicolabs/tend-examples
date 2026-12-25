# The node list, the WireGuard keys, and every file that is made from them.

variable "nodes" {
  type = map(object({
    number = number
    region = optional(string, "fra1")
    size   = optional(string, "s-1vcpu-1gb")
    groups = optional(list(string), [])
  }))

  validation {
    condition     = alltrue([for name in keys(var.nodes) : can(regex("^[a-z][a-z0-9-]{0,61}[a-z0-9]$", name))])
    error_message = "A node's name is a hostname: lower-case letters, digits and \"-\"."
  }
}

variable "clients" {
  type    = map(number)
  default = {}

  validation {
    condition     = alltrue([for name in keys(var.clients) : can(regex("^[a-z][a-z0-9-]{0,14}$", name))])
    error_message = "A client's name becomes a network interface: at most 15 lower-case letters, digits and \"-\"."
  }
  validation {
    condition     = length(setintersection(keys(var.nodes), keys(var.clients))) == 0
    error_message = "A node and a client have the same name."
  }
  validation {
    condition = (
      length(distinct(concat(values(var.nodes)[*].number, values(var.clients)))) == length(var.nodes) + length(var.clients) &&
      alltrue([for n in concat(values(var.nodes)[*].number, values(var.clients)) : floor(n) == n && n >= 1 && n <= 254])
    )
    error_message = "Each node and client needs its own whole number from 1 to 254."
  }
}

resource "wireguard_asymmetric_key" "peer" {
  for_each = toset(concat(keys(var.nodes), keys(var.clients)))
}

locals {
  nodes = {
    for name, node in var.nodes : name => {
      id         = local.droplets[name].id
      ip         = local.droplets[name].ip
      private_ip = local.droplets[name].private_ip
      mesh_ip    = "10.77.0.${node.number}"
      public_key = wireguard_asymmetric_key.peer[name].public_key
      groups     = node.groups
    }
  }
  clients = {
    for name, number in var.clients : name => {
      mesh_ip    = "10.77.0.${number}"
      public_key = wireguard_asymmetric_key.peer[name].public_key
    }
  }
}

# What fleet.hcl reads. The files for tend and ssh go one level up, beside it.
resource "local_file" "mesh" {
  filename        = "${path.module}/../mesh.json"
  file_permission = "0444" # generated
  content = jsonencode({
    nodes = {
      for name, node in local.nodes : name => {
        ip         = node.ip
        mesh_ip    = node.mesh_ip
        public_key = node.public_key
        groups     = node.groups
      }
    }
    clients = local.clients
  })
}

resource "local_file" "ssh_config" {
  filename        = "${path.module}/../ssh_config"
  file_permission = "0444" # generated
  content = templatefile("${path.module}/templates/ssh_config.tftpl", {
    nodes    = local.nodes
    key_file = var.ssh_key.file
  })
}

resource "local_sensitive_file" "node_key" {
  for_each             = var.nodes
  filename             = "${path.module}/../secrets/${each.key}.key"
  content              = wireguard_asymmetric_key.peer[each.key].private_key
  file_permission      = "0600"
  directory_permission = "0700"
}

resource "local_sensitive_file" "client_conf" {
  for_each             = local.clients
  filename             = "${path.module}/../secrets/${each.key}.conf"
  file_permission      = "0600"
  directory_permission = "0700"
  content = templatefile("${path.module}/templates/client.conf.tftpl", {
    mesh_ip     = each.value.mesh_ip
    private_key = wireguard_asymmetric_key.peer[each.key].private_key
    nodes       = local.nodes
  })
}

# Grafana's admin.
resource "random_password" "grafana" {
  length  = 32
  special = false
}

resource "local_sensitive_file" "grafana_password" {
  filename             = "${path.module}/../secrets/grafana-admin"
  content              = random_password.grafana.result
  file_permission      = "0600"
  directory_permission = "0700"
}

# What verify reads.
output "nodes" {
  value = {
    for name, node in local.nodes : name => {
      ip         = node.ip
      private_ip = node.private_ip # in DigitalOcean's network of the region, not in the mesh
      region     = var.nodes[name].region
      mesh_ip    = node.mesh_ip
      groups     = node.groups
    }
  }
}
