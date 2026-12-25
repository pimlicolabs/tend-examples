# Nextcloud on one server

A production Nextcloud on one DigitalOcean droplet, without Docker or an installer:
nginx, PHP-FPM, PostgreSQL and Redis as Nextcloud's admin manual sets them up, the users'
files on a volume, a certificate of Let's Encrypt, a nightly encrypted backup, and a drill
that restores it. Terraform makes the droplet, the volume, the bucket for the backups and
all passwords; tend does everything on the machine.

First [get tend with its postgres provider](../README.md#the-tend-they-need), and put a
DigitalOcean token with full access into `DIGITALOCEAN_TOKEN`. The scripts here also need
`jq`, `curl` and `openssl`. In `cloud.auto.tfvars`, set `ssh_key` to the name of an ssh key
of your account, whose private half is `~/.ssh/<name>`, and put your users in the place of
alice and bob. Then:

```sh
terraform init && terraform apply   # the machine and the bucket: 2 minutes
tend apply -f fleet.hcl --provider postgres=../bin/postgres   # Nextcloud: 4 minutes
./verify                            # does it work, and is nothing else open?
```

The first `./verify` waits up to 5 minutes for Nextcloud's background jobs. Terraform
prints the address: log in as `admin`, with the password in `secrets/users/admin`. The
address is `<ip>.sslip.io`, a public DNS service that leads to the IP in the name. For a
domain of your own, set `domain` in `cloud.auto.tfvars`, and point its A record at the
droplet before the `tend apply`.

## Changing it

After an edit, run the same commands; `tend plan` instead of `tend apply` only shows what
would happen. An edit of `cloud.auto.tfvars` reaches tend through `terraform apply`: without
it, the plan says "No changes". Most changes take 20 seconds, and nobody notices: nginx and PHP reload, and
tend tests a new config of theirs before it takes the place of the old one.

| What | Where |
|---|---|
| Users, their groups, which apps are on and off | `cloud.auto.tfvars` |
| Nextcloud's settings | `tend/cloud/settings.config.php.tmpl` |
| Settings of apps, and the releases of calendar and contacts | `tend/cloud/apps.hcl` |
| PHP and nginx | `tend/cloud/php.ini`, `php-fpm.conf`, `nginx.conf.tmpl` |
| The version of Nextcloud | `tend/cloud/nextcloud.hcl` |

- **An upgrade** is a new version and its checksum. tend turns maintenance mode on, makes a
  backup, replaces the code and runs `occ upgrade`: 2 minutes, one of them without the
  site. It goes to newer versions only, and by one major version at a time.
- **A user who leaves the list** can't log in any more, and what they shared is hidden, but
  their files stay. Back in the list, all of it is there again, with the old password and
  not the new one in `secrets/users/`. To delete the files too:
  `ssh -F ssh_config cloud occ user:delete <name>`.
- **Passwords** in `secrets/users/` are the first ones. Users change theirs in the browser.
  The account `verify` is there for `./verify`, which uploads a file as that user.
- **Settings made in the browser** stay if this config does not name them. Apps can't be
  installed there, since the code belongs to root.

## Backups

Every night after 00:30 UTC restic saves the files, the database and `config.php` to the
bucket, in maintenance mode for some seconds. It keeps all backups of 7 days, then 4 weekly
and 6 monthly ones. One more, now: `ssh -F ssh_config cloud systemctl start nextcloud-backup`.

`./restore-drill` proves that they are good, in 6 minutes: it makes a second machine from the
latest backup, asks it for the file that the first `./verify` uploaded, and deletes the machine
again. On the first day, make a backup after `./verify`, or that file is not in it.

If the real machine is lost: set `restore = true` in `fleet.hcl`, run the three commands,
set it back, and run `tend apply` again, which turns the backups on. Keep a copy of
`secrets/` and `terraform.tfstate` elsewhere: without them nobody can read the backups.

## What it does not do

- Mail: Nextcloud sends none. The settings file says which line to change.
- Nobody has to use two-factor login, since every client that syncs files then needs an app
  password. To turn it on: `occ twofactorauth:enforce --on`.
- Nextcloud 35 runs too, but calls Ubuntu 24.04's PHP 8.3 deprecated, and `./verify` fails.
- `./verify` accepts two complaints of Nextcloud's setup checks: that two-factor login is not
  enforced, and how many warnings and errors last week's log has. A mistyped password is one.
- While the machine reboots, Nextcloud is away, for 20 seconds.

By hand: `ssh -F ssh_config cloud`, then for example `occ status`. The end, with all files
and backups: `terraform destroy`. Until then it costs about $0.70 a day, and $5 a month for
Spaces if your account has none yet.
