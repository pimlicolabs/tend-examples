# The machines, their network and their firewall. The token comes from
# DIGITALOCEAN_TOKEN.

variable "machines" {
  type = set(string)

  validation {
    condition     = alltrue([for name in var.machines : can(regex("^[a-z][a-z0-9-]{0,61}[a-z0-9]$", name))])
    error_message = "A machine's name is a hostname: lower-case letters, digits and \"-\"."
  }
}

variable "primary" {
  type = string

  validation {
    condition     = contains(var.machines, var.primary)
    error_message = "The primary has to be one of the machines."
  }
}

variable "ssh_key" {
  type = string
}

variable "region" {
  type    = string
  default = "fra1" # one that has Spaces too
}

variable "size" {
  type    = string
  default = "s-1vcpu-1gb"
}

data "digitalocean_ssh_key" "admin" {
  name = var.ssh_key
}

resource "digitalocean_tag" "this" {
  name = "tend-ex-postgres-replica"
}

resource "digitalocean_vpc" "this" {
  name   = "tend-ex-postgres-replica"
  region = var.region
}

resource "digitalocean_droplet" "machine" {
  for_each = var.machines

  name     = each.key
  region   = var.region
  size     = var.size
  image    = "ubuntu-24-04-x64"
  vpc_uuid = digitalocean_vpc.this.id
  ssh_keys = [data.digitalocean_ssh_key.admin.id]
  tags     = [digitalocean_tag.this.id]
}

# From the internet: ssh and ping. PostgreSQL only from the VPC. It goes by the
# tag, so it covers new machines too, and the one of the restore drill.
resource "digitalocean_firewall" "this" {
  name = "tend-ex-postgres-replica"
  tags = [digitalocean_tag.this.id]

  inbound_rule {
    protocol         = "tcp"
    port_range       = "22"
    source_addresses = ["0.0.0.0/0", "::/0"]
  }
  inbound_rule {
    protocol         = "icmp"
    source_addresses = ["0.0.0.0/0", "::/0"]
  }
  inbound_rule {
    protocol         = "tcp"
    port_range       = "5432"
    source_addresses = [digitalocean_vpc.this.ip_range]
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
