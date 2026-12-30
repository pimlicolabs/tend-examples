# tend examples

Whole setups on real machines, configured with [tend](https://tendctl.dev/).
Each directory has Terraform files to create machines at DigitalOcean, a
[tend fleet](https://tendctl.dev/docs/guides/fleets/) to configure them and a
`verify` script to check the result from outside.

| Example | What it sets up |
|---|---|
| [wireguard-mesh](wireguard-mesh/) | Droplets in a WireGuard full mesh that a laptop can join, with a test page on every node, PostgreSQL on one, and Prometheus and Grafana that watch them all |
| [k3s-cluster](k3s-cluster/) | A Kubernetes cluster of three k3s servers with embedded etcd and two agents, upgraded node by node |
| [postgres-replica](postgres-replica/) | PostgreSQL 17 with a streaming replica, backups to a Spaces bucket, and a drill that restores them to a new machine |
| [nextcloud](nextcloud/) | Nextcloud on one server without Docker: nginx, PHP, PostgreSQL, Redis, a certificate, nightly backups to a bucket and a drill that restores them |
| [tailscale-host](tailscale-host/) | A server that joins your Tailscale network by itself, with only ssh open to the internet |

## Before you start

- [Install tend](https://tendctl.dev/docs/install/) v0.5.0 or later and run
  `tend --version` to check that it is on your `PATH`. When an example uses
  PostgreSQL, tend downloads the pinned [provider](https://tendctl.dev/docs/guides/providers/)
  automatically. No GitHub token is needed.
- Install Terraform 1.9 or later, OpenSSH and `jq`. The verification scripts
  use Bash and GNU coreutils, including `timeout`. On a Mac, install
  [coreutils](https://formulae.brew.sh/formula/coreutils) and add its `gnubin`
  directory to your `PATH`. Each example lists any extra tools it needs.
- Set `DIGITALOCEAN_TOKEN` in your environment. In the example's
  `terraform/*.auto.tfvars`, replace `tend-sandbox` with your DigitalOcean SSH
  key name and set the matching private key path where shown.
- `postgres-replica` and `nextcloud` also need permission to create Spaces keys.
  Spaces is a paid subscription.

The examples use Linux amd64 droplets. From a Mac or an ARM Linux machine, get
the [Linux amd64 binary](https://tendctl.dev/docs/install/#another-platform)
of the same tend release in the example directory. Add
`--agent-binary linux/amd64=./tend-linux-amd64` to `tend plan`, `tend apply`
and the optional `./restore-drill` commands.

## Running one

Follow the README in the directory you chose. Here is a complete run for the
[k3s cluster](k3s-cluster/README.md#first-time) from a Linux amd64 machine.
Set your SSH key in `k3s-cluster/terraform/nodes.auto.tfvars` first. The
`--parallel 1` flag lets each node come up before the next one starts.

```sh
cd k3s-cluster &&
  chmod 700 . &&
  terraform -chdir=terraform init &&
  terraform -chdir=terraform apply &&
  tend validate -f fleet.hcl &&
  tend apply -f fleet.hcl --parallel 1 &&
  ./verify
```

Terraform writes the JSON inventory and `ssh_config` that tend needs. If
Terraform fails, fix the error and run its apply again before running tend.
Keep the Terraform state and `secrets/` private.

**The machines cost money until you destroy them.** Run
`terraform -chdir=terraform destroy` in the same example directory when
finished. This also deletes any backups the example kept in Spaces.
