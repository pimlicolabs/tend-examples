# tend examples

Whole setups on real machines, configured with [tend](https://github.com/pimlicolabs/tendctl).
Each directory is one example: Terraform makes the machines at DigitalOcean, tend
configures them, and a `verify` script checks the result from outside. In each,
`terraform/` is Terraform's, and `fleet.hcl` with `tend/` is tend's.

| Example | What it sets up |
|---|---|
| [wireguard-mesh](wireguard-mesh/) | Droplets in a WireGuard full mesh that a laptop can join, with a test page on every node, PostgreSQL on one, and Prometheus and Grafana that watch them all |
| [k3s-cluster](k3s-cluster/) | A Kubernetes cluster of three k3s servers with embedded etcd and two agents, upgraded node by node |
| [postgres-replica](postgres-replica/) | PostgreSQL 17 with a streaming replica, backups to a Spaces bucket, and a drill that restores them to a new machine |
| [nextcloud](nextcloud/) | Nextcloud on one server without Docker: nginx, PHP, PostgreSQL, Redis, a certificate, nightly backups to a bucket and a drill that restores them |
| [tailscale-host](tailscale-host/) | A server that joins your Tailscale network by itself, with only ssh open to the internet |

## Running one

Every example needs a DigitalOcean token in `DIGITALOCEAN_TOKEN`, Terraform, and
tend on your `PATH`. Its README has the commands; they are always these:

```sh
terraform -chdir=terraform init     # once
terraform -chdir=terraform apply    # the machines
tend apply -f fleet.hcl             # what runs on them (some examples add a flag)
./verify                            # does it work?
```

`terraform -chdir=terraform destroy` ends it. The machines cost money
until then.

- `postgres-replica` and `nextcloud` keep their backups in a Spaces bucket. The
  token has to be allowed to make Spaces keys, and Spaces is a subscription of
  the account.
- While `terraform apply` changes a machine, and after one that failed, the JSON
  file and `ssh_config` that it writes are missing, and tend says so. Run it again.

## The tend they need

tend on your `PATH`, newer than v0.4.0: the configs use functions that came after it.
The examples that use PostgreSQL also need tend's `postgres` provider, which releases
do not include yet. Build both from a checkout of tendctl at the version you want; a
provider only works with the tend of the same version:

```sh
git -C ~/src/tendctl checkout main
./build-tend ~/src/tendctl postgres   # tend and the postgres provider, into bin/
export PATH="$PWD/bin:$PATH"
```

An example that uses a provider says so, and takes it as
`--provider postgres=../bin/postgres`.
