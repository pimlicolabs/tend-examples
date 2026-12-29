# The list of hosts, and the files that are made from it. Those go one directory up,
# where fleet.hcl and ssh use them.

variable "hosts" {
  type = map(object({
    region = optional(string, "fra1")
    size   = optional(string, "s-1vcpu-1gb")
  }))

  validation {
    condition     = alltrue([for name in keys(var.hosts) : can(regex("^[a-z][a-z0-9-]{0,61}[a-z0-9]$", name))])
    error_message = "A host's name is a hostname: lower-case letters, digits and \"-\"."
  }
}

locals {
  hosts = { for name, droplet in digitalocean_droplet.host : name => { id = droplet.id, ip = droplet.ipv4_address } }
}

# What fleet.hcl reads.
resource "local_file" "hosts" {
  filename        = "${path.module}/../hosts.json"
  file_permission = "0444" # generated
  content         = jsonencode({ hosts = keys(local.hosts) })
}

resource "local_file" "ssh_config" {
  filename        = "${path.module}/../ssh_config"
  file_permission = "0444" # generated
  content = templatefile("${path.module}/templates/ssh_config.tftpl", {
    hosts    = local.hosts
    key_file = var.ssh_key.file
  })
}

# What verify reads: the public address of each.
output "hosts" {
  value = { for name, host in local.hosts : name => host.ip }
}
