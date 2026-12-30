# nginx with a certificate of Let's Encrypt, and PHP.

variable "domain" { type = string }

variable "acme_server" {
  description = "For tries: https://acme-staging-v02.api.letsencrypt.org/directory gives certificates that no browser trusts."
  default     = "https://acme-v02.api.letsencrypt.org/directory"
}

# The settings that Nextcloud asks for, for the web and for occ and cron.php.
file "php_ini" {
  for_each   = toset(["fpm", "cli"])
  path       = "/etc/php/${local.php}/${each.key}/conf.d/90-nextcloud.ini"
  content    = file("php.ini")
  depends_on = apt_package.all
}

file "php_fpm" {
  path       = "/etc/php/${local.php}/fpm/php-fpm.conf"
  content    = file("php-fpm.conf")
  validate   = "php-fpm${local.php} --test --fpm-config %s"
  depends_on = apt_package.all
}

# A reload reads php.ini too, and new code of Nextcloud.
systemd_service "php" {
  name        = "php${local.php}-fpm"
  running     = true
  reloaded_by = [file.php_ini, file.php_fpm, user.www_data, archive.nextcloud, archive.app]
}

# Let's Encrypt asks nginx, on port 80, for a file in this directory. The first time
# that is the default site of nginx' package, which serves the same directory: the
# site below can't start without a certificate. (An exec, since no type of tend gets a
# certificate.)
exec "certificate" {
  command      = "certbot certonly --non-interactive --agree-tos --register-unsafely-without-email --server ${var.acme_server} --webroot --webroot-path /var/www/html --domain ${var.domain}"
  creates      = "/etc/letsencrypt/live/${var.domain}/fullchain.pem"
  irreversible = true
  depends_on   = [apt_package.all, firewall_port.open]
}

# The package's timer renews it, twice a day if it is due.
systemd_service "certbot" {
  name       = "certbot.timer"
  running    = true
  depends_on = apt_package.all
}

file "certbot_hook" {
  path       = "/etc/letsencrypt/renewal-hooks/deploy/reload-nginx"
  content    = "#!/bin/sh\nsystemctl reload nginx\n"
  mode       = "0755"
  depends_on = apt_package.all
}

file "nginx" {
  path       = "/etc/nginx/nginx.conf"
  content    = templatefile("nginx.conf.tmpl", { domain = var.domain, root = archive.nextcloud.path })
  validate   = "nginx -t -q -c %s"
  depends_on = [exec.certificate, exec.install] # nobody sees it half installed
}

systemd_service "nginx" {
  name        = "nginx"
  running     = true
  reloaded_by = file.nginx
}
