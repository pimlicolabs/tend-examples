# PostgreSQL primary and replica, with backups

Two DigitalOcean droplets with PostgreSQL 17: a primary, and a replica that streams
from it through a replication slot. pgBackRest sends WAL and backups to a private
Spaces bucket, and `./restore-drill` proves that they can be restored. PostgreSQL
answers inside the VPC only.

- `terraform/`: Terraform. Makes the droplets, the bucket and the passwords.
- `fleet.hcl`: tend. What runs where.
- `tend/`: tend. What each machine gets, also the one of the drill.
- `verify`, `restore-drill`: check the servers and the backups.
- `postgres.json`, `ssh_config`, `secrets/`: Terraform makes them for tend. Not in git.

First, once:

- Install Terraform 1.9 or newer and `jq`. The README one level up says how to get tend
  and its postgres provider, which you build yourself, with Go.
- Put a DigitalOcean token in `DIGITALOCEAN_TOKEN`. In `terraform/machines.auto.tfvars`,
  set `ssh_key` to the name of your ssh key there. Its private half is `~/.ssh/<that name>`.
- `terraform -chdir=terraform init`

Then, and after every edit, also of the list of machines in that file:

```sh
terraform -chdir=terraform apply                              # machines, bucket, passwords
tend apply -f fleet.hcl --provider postgres=../bin/postgres   # PostgreSQL and backups
./verify                                                      # does it all work?
```

From nothing, Terraform takes about 2 minutes, tend 1 to 2, and `verify` 10 seconds. The
droplets cost about $0.40 a day, and Spaces $5 a month once the account has a bucket.

- A replica starts as a copy of the primary. tend has no order between hosts, so the
  replica waits for the primary, up to 5 minutes, and one `tend apply` does both.
- An application in the VPC uses the database and role `app` on port 5432. The password
  is in `secrets/app.password`. By hand: `ssh -F ssh_config pg-1`.
- The end. The first command deletes the backups too, the second the passwords, which are
  in the state and in `secrets/`: until then, keep them private. Without its state,
  Terraform finds nothing to destroy, so the second waits for the first to succeed.

  ```sh
  terraform -chdir=terraform destroy &&
    rm -rf secrets known_hosts terraform/{,drill/}terraform.tfstate{,.backup}
  ```

## Changes

- **Another replica:** add its name to `machines`. Take it out again, and its slot goes too:
  the apply waits up to a minute until the primary has noticed that the replica is gone.
- **A lost replica:** the same two applies make it again.
- **A setting:** in `tend/db/reload.conf.tmpl` when a reload is enough, otherwise in
  `restart.conf.tmpl`, which restarts all servers at about the same time. PostgreSQL's
  docs say which it is, and `verify` fails while a setting waits for a restart. A wrong
  name or value stops the apply before a server gets it.
- **A lower `max_connections`** (or another limit that a replica needs as high as its
  primary has it): first `tend apply ... --on primary`, then the same without `--on`. All
  at once, the replica does not start again.
- **A new password** (`["replicator"]` or `["app"]`), without a restart: `tend apply` after
  `terraform -chdir=terraform apply -replace='random_password.role["app"]'`

## Another primary

tend does not promote a server. When the list names another primary than there is,
`tend apply` stops with an error on both and leaves them as they are. To switch from
`pg-1` to `pg-2`, while `verify` is all ok:

```sh
ssh -F ssh_config pg-1 systemctl stop postgresql@17-main   # writes stop; pg-2 gets the last ones
ssh -F ssh_config pg-2 pg_ctlcluster 17 main promote       # writes go on, to pg-2
ssh -F ssh_config pg-1 "runuser -u postgres -- touch /var/lib/postgresql/17/main/standby.signal && systemctl start postgresql@17-main"
```

Then set `primary = "pg-2"` and run the three commands from the top: `pg-1` follows
`pg-2`, and so do other replicas. On `pg-1`, the plan forgets the roles and the database:
no data goes, tend only leaves them to `pg-2`. In two tests, writes stopped for 2 and 3 s.
Applications find the primary with all addresses and `target_session_attrs=read-write`.

If the primary is lost, only promote: the replica that has the most
(`select pg_last_wal_receive_lsn()`). Name it in the list, then run the three commands.
The last writes may be missing, since replication is asynchronous. Never start the old
primary again as it was: replace its droplet.

## Backups

WAL goes to the bucket within a minute, a full backup on Sundays and a differential one
on the other days, at 02:00 UTC, from whichever machine is the primary. Two full ones
are kept. `./restore-drill` writes a row, restores the latest backup and all WAL to a new
droplet, looks for the row there and destroys the droplet, in about 3 minutes.

Not covered: automatic failover, connection pooling, monitoring, new versions of
PostgreSQL, and restoring over the primary (`tend/restore/` shows the commands). Nobody
is told when a backup fails.
