# The apps, and the settings that apps keep in the database.

variable "apps" { type = object({ on = set(string), off = set(string) }) }

locals {
  # The apps that do not come with Nextcloud. An upgrade is an edit here. The release
  # has to be for the version of Nextcloud: apps.nextcloud.com says which are. Before one
  # leaves this list, turn it off in cloud.auto.tfvars and apply that.
  releases = {
    calendar = {
      url    = "https://github.com/nextcloud-releases/calendar/releases/download/v6.7.2/calendar-v6.7.2.tar.gz"
      sha256 = "8981692ca06d9afd3111f3e0c5aad8344a32632102f902d260040cdb7de0567b"
    }
    contacts = {
      url    = "https://github.com/nextcloud-releases/contacts/releases/download/v8.10.2/contacts-v8.10.2.tar.gz"
      sha256 = "6f38ac5ab51bcab300def212b9cf71d72cdc99e83282ce928b15f812a7922e0e"
    }
  }

  # Written as "occ config:list" shows them. One that leaves this list keeps its value.
  app_settings = {
    core    = { backgroundjobs_mode = "cron", shareapi_enforce_links_password = true }
    files   = { default_quota = "10 GB" }
    theming = { name = "Example Cloud" }
  }

  # Both in one: whether an app is on is its setting "enabled".
  apps = { for app in toset(concat(tolist(var.apps.on), tolist(var.apps.off), keys(local.app_settings))) : app => merge(
    contains(var.apps.on, app) ? { enabled = "yes" } : {},
    contains(var.apps.off, app) ? { enabled = "no" } : {},
    lookup(local.app_settings, app, {}),
  ) }
}

download "app" {
  for_each = local.releases
  url      = each.value.url
  path     = "/var/cache/nextcloud-app-${each.key}.tar.gz"
  sha256   = each.value.sha256
}

directory "apps" {
  path = "${archive.nextcloud.path}/custom_apps"
}

archive "app" {
  for_each         = local.releases
  path             = "${directory.apps.path}/${each.key}"
  source           = download.app[each.key].path
  sha256           = download.app[each.key].sha256
  strip_components = 1
}

# Nextcloud does not read this file: nextcloud-apps does. In a plan, its lines show
# which app or setting an edit changes.
file "apps" {
  path    = "/etc/nextcloud-apps.json"
  content = "{\n${join(",\n", [for app, settings in local.apps : "  \"${app}\": ${jsonencode(settings)}"])}\n}\n"
}

file "nextcloud_apps" {
  path    = "/usr/local/sbin/nextcloud-apps"
  content = file("nextcloud-apps.sh")
  mode    = "0755"
}

# One exec for all of them and not one for each, since occ takes a second to start, and
# tend asks every "unless" in every plan.
exec "apps" {
  unless       = "nextcloud-apps"
  command      = "nextcloud-apps --fix"
  triggered_by = [file.apps, exec.upgrade] # an upgrade can turn apps on and off
  irreversible = true
  depends_on   = file.nextcloud_apps
}
