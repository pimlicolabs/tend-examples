# Nextcloud on one server

A production Nextcloud on one DigitalOcean droplet, without Docker or an installer:
nginx, PHP-FPM, PostgreSQL and Redis as Nextcloud's admin manual sets them up, the users'
files on a volume, a certificate of Let's Encrypt, and an encrypted backup every night.

- `terraform/`, Terraform: the machine, the bucket, the passwords, the list of users and apps.
  It writes `nextcloud.json`, `ssh_config` and `secrets/` beside itself, for tend.
- `fleet.hcl`, tend: which machine there is, and what it gets
- `tend/`, tend: everything on the machine
- `verify`, a script: checks the site from outside, with an account of its own, `verify`
- `restore-drill`, a script: restores the latest backup to a second machine, and looks at it

First [install tend and the other tools](../README.md#before-you-start). Use a build
of tend with `ephemeral()` support. Version 0.5.0 predates this feature.
Put a DigitalOcean token in `DIGITALOCEAN_TOKEN`. The scripts also need `curl` and
`openssl`. In `terraform/cloud.auto.tfvars`, set `ssh_key` to the name of an ssh key of
your account, whose private half is `~/.ssh/<name>`, and put your users in the place
of alice and bob. Run the following commands from this directory.

```sh
terraform -chdir=terraform init
terraform -chdir=terraform apply                              # machine and bucket: 2 minutes
tend apply -f fleet.hcl                                       # Nextcloud: 3 to 4 minutes
./verify                                                      # does it work?
```

The first `./verify` waits up to 5 minutes for Nextcloud's background jobs. Log in as `admin`
at the address that Terraform prints, with the password in `secrets/users/admin`. sslip.io is
a public DNS service that leads to the IP in the name. For a domain of your own, set `domain`
beside `ssh_key`, and point its A record at the droplet before the `tend apply`.

## Changing it

After an edit, run the same commands without `init`: an edit in `terraform/` reaches tend
through Terraform's `apply`. `tend plan` in place of `tend apply` only shows what would happen.
Most changes take 20 seconds, and nobody notices: nginx and PHP reload, once tend has tested
their new config.

| What | Where |
|---|---|
| Users, their groups, which apps are on and off | `terraform/cloud.auto.tfvars` |
| Nextcloud's settings | `tend/settings.config.php.tmpl` |
| Settings of apps, and the releases of calendar and contacts | `tend/apps.hcl` |
| PHP and nginx | `tend/php.ini`, `php-fpm.conf`, `nginx.conf.tmpl` |
| The version of Nextcloud | `tend/nextcloud.hcl` |

- **An upgrade** is a new version, or the URL of an app's new release, and its checksum. For
  Nextcloud, tend turns maintenance mode on, makes a backup, replaces the code and runs
  `occ upgrade`: the site is away for a minute, or one and a half for a major version. It goes
  to newer versions only, and by one major version at a time. For an app it is 15 seconds,
  without a backup.
- **A user who leaves the list** can't log in any more, and what they shared is hidden, but
  their files stay. Back in the list, all of it is there again, with the old password. To
  delete the files too: `ssh -F ssh_config cloud occ user:delete <name>`.
- **Initial passwords** stay in Terraform's state and `secrets/users/`. tend reads one only
  when `occ user:add` creates an account. Group changes and re-enabling accounts need no
  password. Users can change their name and password in the browser. Older copies of
  tend's state can still contain passwords from before this change.
- **Settings made in the browser** stay if tend's config does not name them. Apps can't be
  installed there.

## Backups

Every night after 00:30 UTC restic saves files, database and `config.php` to the bucket, in
maintenance mode for some seconds, and keeps 7 days, 4 weekly and 6 monthly backups. One
more, now: `ssh -F ssh_config cloud systemctl start nextcloud-backup`. Nobody is told when one
fails: `./verify` says so.

`./restore-drill` proves in 6 minutes that they are good: it asks the second machine for the
file that the first `./verify` uploaded, and deletes the machine again. On the first day, make
a backup after `./verify`, or that file is not in it.

If the real machine is lost: set `restore = true` for `cloud` in `fleet.hcl`, run the
commands, set it back, and run `tend apply` again, which turns the backups on. Without
`secrets/` and `terraform/terraform.tfstate` nobody can read the backups: keep a copy of them.

## What it does not do

- Mail: Nextcloud sends none. The settings file says which line to change.
- Two-factor login is not enforced, since every client that syncs files then needs an app
  password. To turn it on: `occ twofactorauth:enforce --on`.
- Nextcloud 35 runs too, but calls Ubuntu 24.04's PHP 8.3 deprecated, and `./verify` fails.
- `./verify` accepts two complaints of Nextcloud's setup checks: the one about two-factor
  login, and how many warnings last week's log has.

By hand: `ssh -F ssh_config cloud`, then for example `occ status`. The end, with all files and
backups: `terraform -chdir=terraform destroy`. Until then: $0.70 a day, and $5 a month for Spaces.
