# WireGuard mesh

DigitalOcean droplets in a WireGuard full mesh. Terraform makes the machines and
the keys, tend configures them. Every node serves a test page, one runs PostgreSQL,
and one watches them all with Prometheus and Grafana. All of it answers on the mesh only.

`nodes.auto.tfvars` lists the machines and the clients. Terraform writes what tend
needs of them to `mesh.json`. `fleet.hcl` reads that, and says what runs where: it is
written by hand. After any edit:

```sh
terraform apply                     # droplets, keys, mesh.json, client configs
tend apply -f fleet.hcl --provider postgres=../bin/postgres   # WireGuard and services
./verify                            # is it all reachable, and only over the mesh?
```

A new node takes about 2m in Terraform (most of it the first boot) and 40s in tend, a
removed one 25s and 10s, `verify` half a minute. The first apply on the node with
Grafana takes 2m, most of it for its package of 410 MB. The tunnels between the
other nodes stay up. Terraform also says that `mesh.json`, `ssh_config` and the
client configs "must be replaced": that is normal, read its droplet lines.

- First time: `chmod 700 .`, since Terraform's state holds private keys. Name your ssh
  key in `nodes.auto.tfvars`. Then `terraform init`, with a DigitalOcean token in
  `DIGITALOCEAN_TOKEN`, and tend with its postgres provider as the README one level up
  says. `verify` needs Docker and `jq`, and the client `standin`. Every tend command
  takes `--provider postgres=../bin/postgres`.
- `wg0.conf` holds the node's private key, so a plan shows nothing of it. To see
  which peer a plan changes, add `--show-sensitive` to `tend plan`, on a terminal.
- Apply the whole fleet, never `--on` one node: the others need its key too.
- Laptop: copy `secrets/laptop.conf` over and import it in the WireGuard app, or
  `sudo wg-quick up ./laptop.conf`. Test: `curl http://10.77.0.1:8080/` and
  `psql -h 10.77.0.1 -U mesh mesh`. Use addresses: names like `mesh-1.mesh` exist
  on the nodes only. Import it again after a node was added or replaced.
- If `terraform apply` fails, `mesh.json` and `ssh_config` are gone until it
  succeeds. The mesh itself keeps running: fix the line and apply again.
- Laptop lost: `terraform apply -replace='wireguard_asymmetric_key.peer["laptop"]'`,
  then the `tend apply` above. The old key works until that second command.
- A node's `groups` say what else it runs: `db` is PostgreSQL, `monitoring` is
  Prometheus and Grafana.
- By hand: `ssh -F ssh_config mesh-1`, then `wg show`.
- `mesh-1` holds the database. Its data goes with the droplet.

## Monitoring

Open `http://10.77.0.2:3000` on the laptop, the mesh address of the node with the group
`monitoring`. The user is `admin`, and the password is in `secrets/grafana-admin`. The
first page is the dashboard of the nodes. Prometheus itself is on port 9090. It has no
password, and neither has PostgreSQL: whoever is in the mesh can read them.

- Every node runs node_exporter, and Prometheus takes its targets from the fleet: a new
  node shows up after the three commands above, and nobody edits a list.
- A new password: `terraform apply -replace=random_password.grafana`, then `tend apply`.
  Change it there and not in Grafana, where the next `tend apply` would undo it. A
  browser that is logged in stays so.
- An upgrade is an edit of the version, and of the checksum where one is beside it, in
  `tend/base/node_exporter.hcl`, `tend/db/postgres_exporter.hcl`,
  `tend/monitoring/prometheus.hcl` or `grafana.hcl`.
- `monitoring` can move to another node, but its data does not: Prometheus starts empty
  there. The old node keeps the data, and has it again when the group moves back. To
  delete it: `rm -rf /var/lib/prometheus /var/lib/private/prometheus /var/lib/grafana`.
- There are no alerts, and Prometheus keeps 15 days.

## Ending it

- The end: `terraform destroy && rm -rf terraform.tfstate* known_hosts secrets`
