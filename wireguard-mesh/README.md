# WireGuard mesh

DigitalOcean droplets in a WireGuard full mesh. Terraform makes the machines and
the keys, tend configures them. Every node serves a test page and one runs
PostgreSQL; both answer on the mesh only.

`nodes.auto.tfvars` lists the machines and the clients. Terraform writes what tend
needs of them to `mesh.json`. `fleet.hcl` reads that, and says what runs where: it is
written by hand. After any edit:

```sh
terraform apply                     # droplets, keys, mesh.json, client configs
tend apply -f fleet.hcl --provider postgres=../bin/postgres   # WireGuard and services
./verify                            # is it all reachable, and only over the mesh?
```

A new node takes about 1m40s in Terraform (most of it the first boot) and 20s in
tend, a removed one 25s and 5s, `verify` under a minute. The tunnels between the
other nodes stay up. Terraform also says that `mesh.json`, `ssh_config` and the
client configs "must be replaced": that is normal, read its droplet lines.

- First time: `terraform init`, with a DigitalOcean token in `DIGITALOCEAN_TOKEN`, and
  tend with its postgres provider as the README one level up says. Every tend command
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
- By hand: `ssh -F ssh_config mesh-1`, then `wg show`.
- `mesh-1` holds the database. Its data goes with the droplet.
- The end: `terraform destroy && rm -rf terraform.tfstate* known_hosts secrets`
- `terraform.tfstate*` and `secrets/` hold private keys: keep this directory 0700.
