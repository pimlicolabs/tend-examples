# WireGuard mesh

DigitalOcean droplets in a WireGuard full mesh that a laptop can join. Every node serves
a test page, one runs PostgreSQL, and one watches them all with Prometheus and Grafana.
All of it answers on the mesh only.

- `terraform/`, Terraform's: droplets and keys. `nodes.auto.tfvars` lists nodes and clients.
- `fleet.hcl`, tend's: what runs where, written by hand. It reads the nodes from `mesh.json`.
- `tend/`, tend's: `base` is on every node. `db` (PostgreSQL) and `monitoring` (Prometheus
  and Grafana) are on the nodes whose `groups` in `nodes.auto.tfvars` name them.
  `modules/release` is what three of the programs share: a download from GitHub.
- `verify`, a script: is it all reachable, and only over the mesh, by those in the list?
- Not in git, made by Terraform and ssh: `mesh.json`, `ssh_config`, `known_hosts`, `secrets/`.

## First time

1. Get tend and its postgres provider as the README one level up says, and Terraform,
   Docker and `jq`. Put a DigitalOcean token in `DIGITALOCEAN_TOKEN`.
2. In `terraform/nodes.auto.tfvars`, set `ssh_key` to a key that your DigitalOcean account
   has. Keep the client `standin` in the list: `verify` joins the mesh as that one.
3. `chmod 700 . && terraform -chdir=terraform init`. Terraform's state holds private keys.

## Run it

The first time and after any edit, in this directory:

```sh
terraform -chdir=terraform apply    # droplets, keys, mesh.json, client configs
tend apply -f fleet.hcl --provider postgres=../bin/postgres   # WireGuard and services
./verify
```

A new node takes about 2m in Terraform (most of it the first boot) and 40s in tend, a
removed one 25s and 10s, `verify` half a minute. The first apply on the node with
Grafana takes 2m, most of it for its package of 410 MB. The tunnels between the
other nodes stay up. Terraform also says that `mesh.json`, `ssh_config` and the
client configs "must be replaced": that is normal, read its droplet lines.

- **Laptop**: copy `secrets/laptop.conf` over and import it in the WireGuard app, or
  `sudo wg-quick up ./laptop.conf`. Test: `curl http://10.77.0.1:8080/` and
  `psql -h 10.77.0.1 -U mesh mesh`. Use addresses: names like `mesh-1.mesh` exist
  on the nodes only. Import it again after a node was added or replaced.
- **Laptop lost**: `terraform -chdir=terraform apply -replace='wireguard_asymmetric_key.peer["laptop"]'`,
  then the `tend apply` above. The old key works until that second command.
- Apply the whole fleet, never `--on` one node: the others need its key too.
- `wg0.conf` holds the node's private key, so a plan shows nothing of it. To see
  which peer a plan changes, add `--show-sensitive` to `tend plan`, on a terminal.
- If Terraform's apply fails, `mesh.json` and `ssh_config` are gone until it
  succeeds. The mesh itself keeps running: fix the line and apply again.
- By hand: `ssh -F ssh_config mesh-1`, then `wg show`.
- `mesh-1` holds the database. Its data goes with the droplet.
- The end: `terraform -chdir=terraform destroy && rm -rf terraform/terraform.tfstate* known_hosts secrets`

## Monitoring

Open `http://10.77.0.2:3000` on the laptop, the mesh address of the node with the group
`monitoring`. The user is `admin`, the password is in `secrets/grafana-admin`. Prometheus
is on port 9090. It and PostgreSQL have no password: whoever is in the mesh can read them.

- Every node runs node_exporter, and Prometheus takes its targets from the fleet: a new
  node shows up after the three commands above, and nobody edits a list.
- A new password: `terraform -chdir=terraform apply -replace=random_password.grafana`,
  then `tend apply`. In Grafana itself the next `tend apply` would undo it.
- An upgrade is an edit of the version, and of the checksum where one is beside it, in
  the file under `tend/` that is named after the program. A forgotten checksum stops the
  apply at the download, and the old version keeps running.
- `monitoring` can move to another node, but its data does not: Prometheus starts empty
  there. The old node keeps the data, and has it again when the group moves back. To
  delete it: `rm -rf /var/lib/prometheus /var/lib/private/prometheus /var/lib/grafana`.
- There are no alerts, and Prometheus keeps 15 days.
