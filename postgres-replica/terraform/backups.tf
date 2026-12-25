# Where pgBackRest keeps the backups: a private Spaces bucket. DIGITALOCEAN_TOKEN
# is enough, since Terraform makes the keys for Spaces with it too.

# Makes the bucket. No machine gets this one.
resource "digitalocean_spaces_key" "admin" {
  name = "tend-ex-postgres-replica-admin"
  grant {
    bucket     = ""
    permission = "fullaccess"
  }
}

provider "digitalocean" {
  alias             = "spaces"
  spaces_access_id  = digitalocean_spaces_key.admin.access_key
  spaces_secret_key = digitalocean_spaces_key.admin.secret_key
}

resource "random_id" "bucket" {
  byte_length = 4 # bucket names are shared by everybody
}

resource "digitalocean_spaces_bucket" "backups" {
  provider      = digitalocean.spaces
  name          = "tend-ex-postgres-replica-${random_id.bucket.hex}"
  region        = var.region
  acl           = "private"
  force_destroy = true # terraform destroy deletes the backups too
}

# For the database machines, and for the restore drill, which only reads.
resource "digitalocean_spaces_key" "backups" {
  for_each = { write = "readwrite", read = "read" }

  name = "tend-ex-postgres-replica-${each.key}"
  grant {
    bucket     = digitalocean_spaces_bucket.backups.name
    permission = each.value
  }
}

resource "local_sensitive_file" "backup_key" {
  for_each             = digitalocean_spaces_key.backups
  filename             = "${path.module}/../secrets/backup-${each.key}.json"
  file_permission      = "0600"
  directory_permission = "0700"
  content              = jsonencode({ id = each.value.access_key, secret = each.value.secret_key })
}
