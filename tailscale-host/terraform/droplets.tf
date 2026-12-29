# The droplets and their firewall. The token comes from DIGITALOCEAN_TOKEN.

variable "ssh_key" {
  description = "An ssh key by its name in your DigitalOcean account, and its private half on this machine."
  type        = object({ name = string, file = string })
}

data "digitalocean_ssh_key" "admin" {
  name = var.ssh_key.name
}

resource "digitalocean_tag" "tailscale" {
  name = "tend-ex-tailscale-host"
}

resource "digitalocean_droplet" "host" {
  for_each = var.hosts

  name     = each.key
  region   = each.value.region
  size     = each.value.size
  image    = "ubuntu-24-04-x64"
  ssh_keys = [data.digitalocean_ssh_key.admin.id]
  tags     = [digitalocean_tag.tailscale.id]
}

# From the internet: ssh, which tend uses, ping, and Tailscale. Everything else that
# listens on a host is for the tailnet only.
resource "digitalocean_firewall" "tailscale" {
  name = "tend-ex-tailscale-host"
  tags = [digitalocean_tag.tailscale.id]

  inbound_rule {
    protocol         = "tcp"
    port_range       = "22"
    source_addresses = ["0.0.0.0/0", "::/0"]
  }
  # Tailscale works without this one, but then a device behind a strict NAT may reach the
  # host only through Tailscale's relays, which is slower.
  inbound_rule {
    protocol         = "udp"
    port_range       = "41641"
    source_addresses = ["0.0.0.0/0", "::/0"]
  }
  inbound_rule {
    protocol         = "icmp"
    source_addresses = ["0.0.0.0/0", "::/0"]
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
  for_each         = digitalocean_droplet.host
  triggers_replace = each.value.id

  connection {
    host        = each.value.ipv4_address
    user        = "root"
    private_key = file(pathexpand(var.ssh_key.file))
    timeout     = "5m"
  }
  provisioner "remote-exec" {
    inline = ["cloud-init status --wait >/dev/null || [ $? -eq 2 ]"]
  }
}
