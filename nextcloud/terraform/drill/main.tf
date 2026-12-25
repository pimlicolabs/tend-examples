# The machine of the restore drill. ./restore-drill makes it and destroys it. It has a
# state of its own, so a drill never touches the real one.

terraform {
  required_version = ">= 1.9"

  required_providers {
    digitalocean = {
      source  = "digitalocean/digitalocean"
      version = "~> 2.115"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.9"
    }
  }
}

locals {
  like = jsondecode(file("${path.module}/../../nextcloud.json")).drill
}

data "digitalocean_ssh_key" "admin" {
  name = local.like.ssh_key
}

resource "digitalocean_volume" "data" {
  name                     = "tend-ex-nextcloud-drill"
  region                   = local.like.region
  size                     = local.like.data_gb
  initial_filesystem_type  = "ext4"
  initial_filesystem_label = "nextcloud"
  tags                     = ["tend-ex-nextcloud"]
}

resource "digitalocean_droplet" "drill" {
  name       = "tend-ex-nextcloud-drill"
  region     = local.like.region
  size       = local.like.size
  image      = "ubuntu-24-04-x64"
  volume_ids = [digitalocean_volume.data.id]
  ssh_keys   = [data.digitalocean_ssh_key.admin.id]
  tags       = ["tend-ex-nextcloud"] # the firewall goes by it

  connection {
    host        = self.ipv4_address
    user        = "root"
    private_key = file(pathexpand("~/.ssh/${local.like.ssh_key}"))
    timeout     = "5m"
  }
  provisioner "remote-exec" {
    inline = ["cloud-init status --wait >/dev/null || [ $? -eq 2 ]"]
  }
}

# What fleet.hcl reads while there is a drill.
resource "local_file" "drill" {
  filename        = "${path.module}/../../drill.json"
  file_permission = "0444" # generated
  content = jsonencode({
    domain = "${digitalocean_droplet.drill.ipv4_address}.sslip.io"
    volume = digitalocean_volume.data.name
  })
}

resource "local_file" "ssh_config" {
  filename        = "${path.module}/../../drill.ssh_config"
  file_permission = "0444" # generated
  content = templatefile("${path.module}/../templates/ssh_config.tftpl", {
    name    = "drill"
    id      = digitalocean_droplet.drill.id
    ip      = digitalocean_droplet.drill.ipv4_address
    ssh_key = local.like.ssh_key
  })
}
