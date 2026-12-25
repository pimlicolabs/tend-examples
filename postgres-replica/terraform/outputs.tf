# The passwords, and every file that is made for tend and ssh. They lie one level
# up, beside fleet.hcl.

resource "random_password" "role" {
  for_each = toset(["app", "replicator"])
  length   = 32
  special  = false # it goes into a .pgpass file, where ":" and "\" mean something
}

resource "local_sensitive_file" "password" {
  for_each             = random_password.role
  filename             = "${path.module}/../secrets/${each.key}.password"
  content              = each.value.result
  file_permission      = "0600"
  directory_permission = "0700"
}

# What fleet.hcl reads.
resource "local_file" "postgres" {
  filename        = "${path.module}/../postgres.json"
  file_permission = "0444" # generated
  content = jsonencode({
    machines = {
      for name, droplet in digitalocean_droplet.machine : name => {
        ip         = droplet.ipv4_address
        private_ip = droplet.ipv4_address_private
      }
    }
    primary  = var.primary
    vpc_cidr = digitalocean_vpc.this.ip_range
    backups = {
      bucket   = digitalocean_spaces_bucket.backups.name
      endpoint = "${var.region}.digitaloceanspaces.com"
      region   = var.region
    }
    # For the restore drill, which makes a machine of its own.
    drill = {
      size     = var.size
      vpc_uuid = digitalocean_vpc.this.id
      ssh_key  = var.ssh_key
    }
  })
}

resource "local_file" "ssh_config" {
  filename        = "${path.module}/../ssh_config"
  file_permission = "0444" # generated
  content = templatefile("${path.module}/templates/ssh_config.tftpl", {
    ssh_key  = var.ssh_key
    machines = { for name, droplet in digitalocean_droplet.machine : name => { id = droplet.id, ip = droplet.ipv4_address } }
  })
}
