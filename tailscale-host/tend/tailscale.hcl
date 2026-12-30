# Tailscale, from its own repository, and the host's login to your tailnet.

apt_repository "tailscale" {
  name  = "tailscale"
  url   = "https://pkgs.tailscale.com/stable/ubuntu"
  suite = host.os.codename
  key   = file("tailscale.asc") # https://pkgs.tailscale.com/stable/ubuntu/noble.gpg
}

apt_package "tailscale" {
  name       = "tailscale"
  version    = "1.106.6" # an upgrade is an edit here; the package restarts tailscaled
  depends_on = apt_repository.tailscale
}

systemd_service "tailscaled" {
  name       = "tailscaled"
  running    = true
  depends_on = apt_package.tailscale
}

# The key that lets the host into your tailnet. It is needed for the login only.
file "authkey" {
  path    = "/etc/tailscale-authkey"
  content = sensitive(file("../secrets/authkey"))
  mode    = "0600"
}

# No type of tend logs in to Tailscale. "status" fails when the host is logged out, waits
# for an approval, or was stopped with "tailscale down": then this brings it back. In the
# tailnet, the host has the name that it has itself.
exec "login" {
  unless     = "tailscale status --peers=false"
  command    = "tailscale up --auth-key=file:${file.authkey.path} --timeout=60s"
  undo       = "tailscale logout"
  depends_on = systemd_service.tailscaled
}
