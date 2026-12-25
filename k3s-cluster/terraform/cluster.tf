# The node list, the cluster's token, and every file that is made from them. Those
# go one directory up, where fleet.hcl and ssh use them.

variable "nodes" {
  type = map(object({
    role  = string
    first = optional(bool, false)
    size  = optional(string, "s-2vcpu-2gb")
  }))

  validation {
    condition     = alltrue([for name in keys(var.nodes) : can(regex("^[a-z][a-z0-9-]{0,61}[a-z0-9]$", name))])
    error_message = "A node's name is a hostname: lower-case letters, digits and \"-\"."
  }
  validation {
    condition     = alltrue([for node in values(var.nodes) : contains(["server", "agent"], node.role)])
    error_message = "A node's role is \"server\" or \"agent\"."
  }
  validation {
    condition     = [for node in values(var.nodes) : node.role if node.first] == ["server"]
    error_message = "Exactly one node has first = true, and it is a server."
  }
}

# What a node shows to join the cluster. Whoever has it can add a server.
resource "random_password" "token" {
  length  = 48
  special = false
}

resource "local_sensitive_file" "token" {
  filename             = "${path.module}/../secrets/token"
  content              = random_password.token.result
  file_permission      = "0600"
  directory_permission = "0700"
}

locals {
  nodes = {
    for name, node in var.nodes : name => {
      id         = digitalocean_droplet.node[name].id
      ip         = digitalocean_droplet.node[name].ipv4_address
      private_ip = digitalocean_droplet.node[name].ipv4_address_private
      role       = node.role
      first      = node.first
    }
  }
}

# What fleet.hcl reads.
resource "local_file" "cluster" {
  filename        = "${path.module}/../cluster.json"
  file_permission = "0444" # generated
  content = jsonencode({
    nodes = {
      for name, node in local.nodes : name => {
        private_ip = node.private_ip
        role       = node.role
        first      = node.first
      }
    }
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

output "nodes" {
  value = { for name, node in local.nodes : name => { ip = node.ip, private_ip = node.private_ip, role = node.role } }
}
