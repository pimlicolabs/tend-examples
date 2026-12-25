# Nextcloud on one server

A production Nextcloud on one DigitalOcean droplet, without Docker or an installer:
nginx, PHP-FPM, PostgreSQL and Redis as Nextcloud's admin manual sets them up, the
files on a volume of their own, a certificate of Let's Encrypt, a nightly backup, and
a drill that restores it. Terraform makes the machine, the bucket for the backups and
the passwords, and tend does everything on the machine.

```sh
terraform init && terraform apply   # the droplet, its volume, the bucket
tend apply -f fleet.hcl --provider postgres=../bin/postgres   # Nextcloud
./verify                            # does it work, and is nothing else open?
```
