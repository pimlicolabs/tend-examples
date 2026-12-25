# The apps and the users, their first passwords, and the files for tend and ssh.

variable "apps" {
  type = object({ on = set(string), off = set(string) })

  validation {
    condition     = length(setintersection(var.apps.on, var.apps.off)) == 0
    error_message = "An app is in both lists."
  }
}

variable "users" {
  type = map(object({
    name   = string
    groups = optional(set(string), [])
  }))

  validation {
    condition     = alltrue([for name in keys(var.users) : can(regex("^[a-z][a-z0-9_-]*$", name)) && !contains(["admin", "verify"], name)])
    error_message = "A user's name has lower-case letters, digits, \"_\" and \"-\". The users \"admin\" and \"verify\" are made anyway."
  }
  validation {
    condition     = alltrue([for group in flatten([for user in var.users : tolist(user.groups)]) : can(regex("^[a-z][a-z0-9_-]*$", group))])
    error_message = "A group's name has lower-case letters, digits, \"_\" and \"-\"."
  }
}

# Nextcloud's own password rules want one of each kind.
resource "random_password" "user" {
  for_each    = toset(concat(["admin", "verify"], keys(var.users)))
  length      = 24
  special     = false
  min_lower   = 1
  min_upper   = 1
  min_numeric = 1
}

resource "local_sensitive_file" "user" {
  for_each             = random_password.user
  filename             = "${path.module}/secrets/users/${each.key}"
  content              = each.value.result
  file_permission      = "0600"
  directory_permission = "0700"
}

locals {
  addresses = { for name, droplet in digitalocean_droplet.machine : name => droplet.ipv4_address }
  domains = {
    for name, address in local.addresses : name => name == "cloud" && var.domain != null ? var.domain : "${address}.sslip.io"
  }
}

# What fleet.hcl reads.
resource "local_file" "nextcloud" {
  filename        = "${path.module}/nextcloud.json"
  file_permission = "0444" # generated
  content = jsonencode({
    machines = { for name, address in local.addresses : name => { domain = local.domains[name], volume = digitalocean_volume.data[name].name } }
    apps     = var.apps
    users    = var.users
  })
}

resource "local_file" "ssh_config" {
  filename        = "${path.module}/ssh_config"
  file_permission = "0444" # generated
  content = templatefile("${path.module}/templates/ssh_config.tftpl", {
    ssh_key  = var.ssh_key
    machines = { for name, droplet in digitalocean_droplet.machine : name => { id = droplet.id, ip = droplet.ipv4_address } }
  })
}

output "address" {
  value = local.addresses["cloud"]
}

output "url" {
  value = "https://${local.domains["cloud"]}/"
}
