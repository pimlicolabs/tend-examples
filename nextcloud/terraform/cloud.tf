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
  filename             = "${path.module}/../secrets/users/${each.key}"
  content              = each.value.result
  file_permission      = "0600"
  directory_permission = "0700"
}

locals {
  address = digitalocean_droplet.cloud.ipv4_address
  domain  = var.domain != null ? var.domain : "${local.address}.sslip.io"
}

# What fleet.hcl reads. The drill is for drill/, which makes a machine like this one.
resource "local_file" "nextcloud" {
  filename        = "${path.module}/../nextcloud.json"
  file_permission = "0444" # generated
  content = jsonencode({
    domain = local.domain
    volume = digitalocean_volume.data.name
    apps   = var.apps
    users  = var.users
    drill  = { region = var.region, size = var.size, data_gb = var.data_gb, ssh_key = var.ssh_key }
  })
}

resource "local_file" "ssh_config" {
  filename        = "${path.module}/../ssh_config"
  file_permission = "0444" # generated
  content = templatefile("${path.module}/templates/ssh_config.tftpl", {
    name    = "cloud"
    id      = digitalocean_droplet.cloud.id
    ip      = local.address
    ssh_key = var.ssh_key
  })
}

output "address" {
  value = local.address
}

output "url" {
  value = "https://${local.domain}/"
}
