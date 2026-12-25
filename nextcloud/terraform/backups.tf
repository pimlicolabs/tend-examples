# Where restic keeps the backups: a private Spaces bucket. DIGITALOCEAN_TOKEN is
# enough, since Terraform makes the keys for Spaces with it too.

# Makes the bucket. No machine gets this one.
resource "digitalocean_spaces_key" "admin" {
  name = "tend-ex-nextcloud-admin"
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
  name          = "tend-ex-nextcloud-${random_id.bucket.hex}"
  region        = var.region
  acl           = "private"
  force_destroy = true # terraform destroy deletes the backups too
}

# The machine of the restore drill can only read them.
resource "digitalocean_spaces_key" "backups" {
  for_each = { cloud = "readwrite", drill = "read" }

  name = "tend-ex-nextcloud-${each.key}"
  grant {
    bucket     = digitalocean_spaces_bucket.backups.name
    permission = each.value
  }
}

# restic encrypts what it puts there. Without this password nobody can read it.
resource "random_password" "restic" {
  length  = 40
  special = false
}

resource "local_sensitive_file" "restic" {
  for_each             = digitalocean_spaces_key.backups
  filename             = "${path.module}/../secrets/restic-${each.key}.env"
  file_permission      = "0600"
  directory_permission = "0700"
  content              = <<-EOT
    RESTIC_REPOSITORY=s3:https://${var.region}.digitaloceanspaces.com/${digitalocean_spaces_bucket.backups.name}
    RESTIC_PASSWORD=${random_password.restic.result}
    AWS_ACCESS_KEY_ID=${each.value.access_key}
    AWS_SECRET_ACCESS_KEY=${each.value.secret_key}
  EOT
}
