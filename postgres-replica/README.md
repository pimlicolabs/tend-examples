# PostgreSQL primary and replica, with backups

Two DigitalOcean droplets with PostgreSQL 17: a primary, and a replica that streams
from it through a replication slot. pgBackRest sends WAL and backups to a private
Spaces bucket, and one command restores them to a new machine to prove that they
work. PostgreSQL answers inside the VPC only.

`machines.auto.tfvars` lists the machines and says which one is the primary.
Terraform makes them, the bucket, its keys and the passwords, and writes what tend
needs to `postgres.json` and `secrets/`. `fleet.hcl` reads that. After any edit:

```sh
terraform apply                     # droplets, VPC, firewall, bucket, passwords
tend apply -f fleet.hcl --provider postgres=../bin/postgres   # PostgreSQL
./verify                            # replication, backups, and nothing open
```

From nothing that takes TF_TIME, TEND_TIME and 10 seconds. It costs about $0.40 a day
for the droplets, and $5 a month for Spaces if your account does not have it yet.

- First time: set `ssh_key` in `machines.auto.tfvars`, `terraform init`, with a
  DigitalOcean token in `DIGITALOCEAN_TOKEN`, and tend with its postgres provider as
  the README one level up says. You need `jq` too.
- One `tend apply` is enough, although a replica starts as a copy of the primary:
  it waits up to 5 minutes for the primary. So apply both, or the primary first.
- An application connects from the VPC: database and role `app`, port 5432, the
  password in `secrets/app.password`.
