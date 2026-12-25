# Nextcloud on one server

A production Nextcloud on one DigitalOcean droplet, without Docker or an installer:
nginx, PHP-FPM, PostgreSQL and Redis as Nextcloud's admin manual sets them up, the
users' files on a volume, a certificate of Let's Encrypt, a nightly encrypted backup,
and a drill that restores it. Terraform makes the droplet, the volume, the bucket for
the backups and all passwords; tend does everything on the machine.

First [get tend with its postgres provider](../README.md#the-tend-they-need), and put a
DigitalOcean token that may do everything into `DIGITALOCEAN_TOKEN`. In
`cloud.auto.tfvars`, name an ssh key of your account in `ssh_key`. Then:

```sh
terraform init && terraform apply   # the machine and the bucket: @TF@
tend apply -f fleet.hcl --provider postgres=../bin/postgres   # Nextcloud: @TEND@
./verify                            # does it work, and is nothing else open?
```

Terraform prints the address. Log in as `admin`, with the password in
`secrets/users/admin`. Without a domain of yours the address is `<ip>.sslip.io`, a
public DNS service that leads to the IP in the name. For one of your own, set `domain` in
`cloud.auto.tfvars` and point its A record at the droplet before the `tend apply`.

## Changing it

After an edit, run the same commands; `tend plan` in the place of `tend apply` shows
what would happen. `terraform apply` is only needed after `cloud.auto.tfvars`.

| What | Where |
|---|---|
| Users, their groups, which apps are on and off | `cloud.auto.tfvars` |
| Nextcloud's settings | `tend/cloud/settings.config.php.tmpl` |
| Settings that apps keep in the database, releases of the calendar and contacts | `tend/cloud/apps.hcl` |
| PHP and nginx | `tend/cloud/php.ini`, `php-fpm.conf`, `nginx.conf.tmpl` |
| The version of Nextcloud | `tend/cloud/nextcloud.hcl` |

- **An upgrade** is a new version and its checksum. tend turns maintenance mode on,
  makes a backup, replaces the code and runs `occ upgrade`: @UPGRADE@. One major
  version at a time, and first look if there are releases of the apps for it.
- **A user who leaves the list** is disabled: no login, and what they shared is hidden
  from the others, but the files stay. Back in the list, all of it is there again, with
  the old password and not the new one in `secrets/users/`. To delete the files:
  `ssh -F ssh_config cloud occ user:delete <name>`.
- **Passwords** are only the first ones. Users change theirs in the browser, and tend
  leaves them alone.
- **Settings made in the browser** or with `occ` stay if this config does not name them,
  except those in `config.php`, which tend deletes. There is no app store in the browser,
  since the code belongs to root.

## Backups

Every night at 00:30 UTC restic saves the files, the database and `config.php` to the
bucket, with Nextcloud in maintenance mode for that time. It keeps 7 daily, 4 weekly and
6 monthly ones. `./restore-drill` proves that they are good: it makes a second machine
from the latest one, asks it for a file that `./verify` uploaded, and deletes it again
(@DRILL@).

If the real machine is lost, set `restore = true` in `fleet.hcl`, run the commands from
above, set it back and run `tend apply` again, which turns the backups on. Keep a copy of
`secrets/` and `terraform.tfstate` elsewhere: without the password in there nobody can
read the backups.

## What it does not do

- Mail: Nextcloud sends none. The settings file says which line to change.
- Two-factor login is there, but nobody has to use it, since every client that syncs
  files then needs an app password. To turn it on: `occ twofactorauth:enforce --on`.
- Office documents, video calls with many people and full-text search need more servers.
- One machine: while it reboots, Nextcloud is away.

`./verify` accepts two hints of Nextcloud's own setup checks: that one, and
the number of warnings and errors in last week's log. A mistyped password is one of
those, and so is every try of a client whose user is disabled.

By hand: `ssh -F ssh_config cloud`, then for example `occ status`. The end, with all
files and backups: `terraform destroy`. Until then it costs about @COST@ a day.
