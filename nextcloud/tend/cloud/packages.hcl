# Everything from Ubuntu's own repository, installed by one apt-get.

locals {
  php = "8.3" # Ubuntu 24.04's
}

apt_package "all" {
  for_each = toset(concat(
    ["nginx", "certbot", "postgresql-16", "redis-server", "restic", "ufw", "jq"],
    # The modules that Nextcloud requires and recommends.
    [for module in ["fpm", "cli", "apcu", "bcmath", "curl", "gd", "gmp", "imagick", "intl", "mbstring", "pgsql", "redis", "xml", "zip"] : "php${local.php}-${module}"],
    ["libmagickcore-6.q16-7-extra"], # SVG for imagick
  ))
  name = each.key
}
