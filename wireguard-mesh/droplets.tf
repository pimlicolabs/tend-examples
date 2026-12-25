# The droplets and their firewall. The token comes from DIGITALOCEAN_TOKEN.

variable "ssh_key" {
  type = object({
    name = string # in the DigitalOcean account
    file = string # its private half, on this machine
  })
}

data "digitalocean_ssh_key" "admin" {
  name = var.ssh_key.name
}

resource "digitalocean_tag" "mesh" {
  name = "tend-mesh"
}

resource "digitalocean_droplet" "node" {
  for_each = var.nodes

  name     = each.key
  region   = each.value.region
  size     = each.value.size
  image    = "ubuntu-24-04-x64"
  ssh_keys = [data.digitalocean_ssh_key.admin.id]
  tags     = [digitalocean_tag.mesh.id]
}

# From the internet: ssh, WireGuard and ping. It goes by the tag, so it covers
# new nodes too. Everything else is left out: only the mesh reaches it.
resource "digitalocean_firewall" "mesh" {
  name = "tend-mesh"
  tags = [digitalocean_tag.mesh.id]

  inbound_rule {
    protocol         = "tcp"
    port_range       = "22"
    source_addresses = ["0.0.0.0/0", "::/0"]
  }
  inbound_rule {
    protocol         = "udp"
    port_range       = "51820"
    source_addresses = ["0.0.0.0/0", "::/0"]
  }
  inbound_rule {
    protocol         = "icmp"
    source_addresses = ["0.0.0.0/0", "::/0"]
  }

  outbound_rule {
    protocol              = "tcp"
    port_range            = "1-65535"
    destination_addresses = ["0.0.0.0/0", "::/0"]
  }
  outbound_rule {
    protocol              = "udp"
    port_range            = "1-65535"
    destination_addresses = ["0.0.0.0/0", "::/0"]
  }
  outbound_rule {
    protocol              = "icmp"
    destination_addresses = ["0.0.0.0/0", "::/0"]
  }
}

# terraform apply ends when tend can start: sshd answers and the first boot is
# over. cloud-init's exit code 2 is "done, with recoverable errors".
resource "terraform_data" "ready" {
  for_each         = digitalocean_droplet.node
  triggers_replace = each.value.id

  connection {
    host        = each.value.ipv4_address
    user        = "root"
    private_key = file(pathexpand(var.ssh_key.file))
    timeout     = "5m"
  }
  provisioner "remote-exec" {
    inline = ["cloud-init status --wait || [ $? -eq 2 ]"]
  }
}

locals {
  droplets = { for name, d in digitalocean_droplet.node : name => { id = d.id, ip = d.ipv4_address, private_ip = d.ipv4_address_private } }
}
