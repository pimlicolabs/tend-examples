# A program from its release at GitHub, in /opt/<program>. This is how Prometheus and
# its exporters name their files.

variable "repository" { type = string } # such as prometheus/node_exporter
variable "version" { type = string }
variable "sha256" { type = string } # from the release's sha256sums.txt

locals {
  program = split("/", var.repository)[1]
}

download "release" {
  url    = "https://github.com/${var.repository}/releases/download/v${var.version}/${local.program}-${var.version}.linux-amd64.tar.gz"
  path   = "/var/cache/${local.program}-${var.version}.tar.gz"
  sha256 = var.sha256
}

archive "release" {
  path             = "/opt/${local.program}"
  source           = download.release.path
  sha256           = download.release.sha256
  strip_components = 1
}

output "path" {
  value = archive.release.path
}
