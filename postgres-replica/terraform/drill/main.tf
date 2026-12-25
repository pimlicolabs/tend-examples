# The machine of the restore drill. ./restore-drill makes it and destroys it. It
# has a state of its own, so a drill never touches the database machines.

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
  pg = jsondecode(file("${path.module}/../../postgres.json"))
}

data "digitalocean_ssh_key" "admin" {
  name = local.pg.drill.ssh_key
}

resource "digitalocean_droplet" "drill" {
  name     = "pg-drill"
  region   = local.pg.backups.region
  size     = local.pg.drill.size
  image    = "ubuntu-24-04-x64"
  vpc_uuid = local.pg.drill.vpc_uuid
  ssh_keys = [data.digitalocean_ssh_key.admin.id]
  tags     = ["tend-ex-postgres-replica"] # the firewall goes by it

  connection {
    host        = self.ipv4_address
    user        = "root"
    private_key = file(pathexpand("~/.ssh/${local.pg.drill.ssh_key}"))
    timeout     = "5m"
  }
  provisioner "remote-exec" {
    inline = ["cloud-init status --wait >/dev/null || [ $? -eq 2 ]"]
  }
}

resource "local_file" "ssh_config" {
  filename        = "${path.module}/../../ssh_config.drill"
  file_permission = "0444" # generated
  content = templatefile("${path.module}/../templates/ssh_config.tftpl", {
    ssh_key  = local.pg.drill.ssh_key
    machines = { pg-drill = { id = digitalocean_droplet.drill.id, ip = digitalocean_droplet.drill.ipv4_address } }
  })
}
