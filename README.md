# tend examples

Whole setups on real machines, configured with [tend](https://github.com/pimlicolabs/tendctl).
Each directory is one example: Terraform makes the machines at DigitalOcean, tend
configures them, and a `verify` script checks the result from outside.

| Example | What it sets up |
|---|---|
| [wireguard-mesh](wireguard-mesh/) | Droplets in a WireGuard full mesh that a laptop can join, with a test page on every node, PostgreSQL on one, and Prometheus and Grafana that watch them all |
| [k3s-cluster](k3s-cluster/) | A Kubernetes cluster of three k3s servers with embedded etcd and two agents, upgraded node by node |
| [postgres-replica](postgres-replica/) | PostgreSQL 17 with a streaming replica, backups to a Spaces bucket, and a drill that restores them to a new machine |

## Running one

Every example needs a DigitalOcean token in `DIGITALOCEAN_TOKEN`, Terraform, and
tend on your `PATH`. Its README has the commands; they are always these three:

```sh
terraform init && terraform apply   # the machines
tend apply -f fleet.hcl             # what runs on them (some examples add a flag)
./verify                            # does it work?
```

`terraform destroy` in the example's directory ends it. The machines cost money
until then.

## The tend they need

The examples use features that are in tend's main branch and in no release yet
(after v0.3.0). Build it from a checkout of tendctl:

```sh
./build-tend ~/src/tendctl postgres   # tend and the postgres provider, into bin/
export PATH="$PWD/bin:$PATH"
```

An example that uses a provider says so, and takes it as
`--provider postgres=../bin/postgres`.
