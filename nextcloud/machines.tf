# The droplet with its volume, and the cloud firewall. The token comes from
# DIGITALOCEAN_TOKEN.

variable "ssh_key" {
  type = string
}

variable "domain" {
  type    = string
  default = null
}

variable "region" {
  type    = string
  default = "fra1" # one that has Spaces too, for the backups
}

variable "size" {
  type    = string
  default = "s-2vcpu-2gb"
}

variable "data_gb" {
  description = "The size of the volume with the users' files. It can grow, but not shrink."
  type        = number
  default     = 10
}

# ./restore-drill sets this, for a second machine that gets the latest backup.
variable "drill" {
  type    = bool
  default = false
}

locals {
  machines = toset(concat(["cloud"], var.drill ? ["drill"] : []))
}

data "digitalocean_ssh_key" "admin" {
  name = var.ssh_key
}

resource "digitalocean_tag" "this" {
  name = "tend-ex-nextcloud"
}

# The users' files. tend finds the volume by its label and mounts it.
resource "digitalocean_volume" "data" {
  for_each                 = local.machines
  name                     = "tend-ex-nextcloud-${each.key}"
  region                   = var.region
  size                     = var.data_gb
  initial_filesystem_type  = "ext4"
  initial_filesystem_label = "nextcloud"
  tags                     = [digitalocean_tag.this.id]
}

resource "digitalocean_droplet" "machine" {
  for_each   = local.machines
  name       = "tend-ex-nextcloud-${each.key}"
  region     = var.region
  size       = var.size
  image      = "ubuntu-24-04-x64"
  volume_ids = [digitalocean_volume.data[each.key].id]
  ssh_keys   = [data.digitalocean_ssh_key.admin.id]
  tags       = [digitalocean_tag.this.id]
}

# It goes by the tag. The machine has a firewall of its own that says the same.
resource "digitalocean_firewall" "this" {
  name = "tend-ex-nextcloud"
  tags = [digitalocean_tag.this.id]

  dynamic "inbound_rule" {
    for_each = ["22", "80", "443"]
    content {
      protocol         = "tcp"
      port_range       = inbound_rule.value
      source_addresses = ["0.0.0.0/0", "::/0"]
    }
  }

  dynamic "outbound_rule" {
    for_each = ["tcp", "udp"]
    content {
      protocol              = outbound_rule.value
      port_range            = "1-65535"
      destination_addresses = ["0.0.0.0/0", "::/0"]
    }
  }
  outbound_rule {
    protocol              = "icmp"
    destination_addresses = ["0.0.0.0/0", "::/0"]
  }
}

# terraform apply ends when tend can start: sshd answers and the first boot is
# over. cloud-init's exit code 2 is "done, with recoverable errors".
resource "terraform_data" "ready" {
  for_each         = digitalocean_droplet.machine
  triggers_replace = each.value.id

  connection {
    host        = each.value.ipv4_address
    user        = "root"
    private_key = file(pathexpand("~/.ssh/${var.ssh_key}"))
    timeout     = "5m"
  }
  provisioner "remote-exec" {
    inline = ["cloud-init status --wait >/dev/null || [ $? -eq 2 ]"]
  }
}
