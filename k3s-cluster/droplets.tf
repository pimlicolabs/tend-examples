# The droplets, their network and their firewall. The token comes from
# DIGITALOCEAN_TOKEN.

variable "ssh_key" {
  description = "An ssh key by its name in your DigitalOcean account, and its private half on this machine."
  type        = object({ name = string, file = string })
  default     = { name = "tend-sandbox", file = "~/.ssh/tend-sandbox" }
}

variable "region" {
  type    = string
  default = "fra1"
}

data "digitalocean_ssh_key" "admin" {
  name = var.ssh_key.name
}

resource "digitalocean_tag" "k3s" {
  name = "tend-ex-k3s-cluster"
}

# The nodes talk to each other here. The range must not meet those that k3s gives
# to pods and services, 10.42.0.0/16 and 10.43.0.0/16.
resource "digitalocean_vpc" "k3s" {
  name     = "tend-ex-k3s-cluster"
  region   = var.region
  ip_range = "10.78.0.0/24"
}

resource "digitalocean_droplet" "node" {
  for_each = var.nodes

  name     = each.key
  region   = var.region
  size     = each.value.size
  image    = "ubuntu-24-04-x64"
  vpc_uuid = digitalocean_vpc.k3s.id
  ssh_keys = [data.digitalocean_ssh_key.admin.id]
  tags     = [digitalocean_tag.k3s.id]
}

# From the internet: ssh and ping. From the other nodes: everything. So the API,
# the kubelet, etcd and the node ports answer inside the cluster only.
resource "digitalocean_firewall" "k3s" {
  name = "tend-ex-k3s-cluster"
  tags = [digitalocean_tag.k3s.id]

  inbound_rule {
    protocol         = "tcp"
    port_range       = "22"
    source_addresses = ["0.0.0.0/0", "::/0"]
  }
  inbound_rule {
    protocol         = "icmp"
    source_addresses = ["0.0.0.0/0", "::/0"]
  }
  dynamic "inbound_rule" {
    for_each = ["tcp", "udp"]
    content {
      protocol    = inbound_rule.value
      port_range  = "1-65535"
      source_tags = [digitalocean_tag.k3s.id]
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
