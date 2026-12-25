# k3s cluster

A Kubernetes cluster at DigitalOcean: three [k3s](https://k3s.io) servers with embedded
etcd and two agents, in a network of their own. It deploys nothing to Kubernetes, but
for one small web server that shows that the cluster works.

- `terraform/`: Terraform's. The machines, their network, the cluster's token, and
  `nodes.auto.tfvars`, the list of nodes. It writes `cluster.json` and `ssh_config`.
- `fleet.hcl`: tend's. Reads `cluster.json`, says what runs where and which k3s release.
- `tend/`: tend's. The configs: `node/` for all hosts, `server/` and `agent/` for a role.
- `verify`: neither's. A script that checks the result, from inside and outside.

## First time

1. Get tend as the README one level up says, and `jq`. Set `DIGITALOCEAN_TOKEN`.
2. In `terraform/nodes.auto.tfvars`, set `ssh_key` to an ssh key that your DigitalOcean
   account has, and its private half on your machine.
3. `chmod 700 . && terraform -chdir=terraform init`. The Terraform state and `secrets/`
   will hold the token, and whoever has that can add a server to the cluster.

## Run it

The first time and after every edit:

```sh
terraform -chdir=terraform apply        # droplets, network, token, cluster.json
tend apply -f fleet.hcl --parallel 1    # k3s, one node after the other
./verify                                # is it well, and closed from outside?
```

The first time takes about two minutes in Terraform, two in tend and a few seconds in
`verify`. The five droplets cost about $3.20 a day. The end:
`terraform -chdir=terraform destroy && rm -rf terraform/terraform.tfstate* known_hosts secrets`

**Keep `--parallel 1`.** A changed release or setting restarts k3s. With it, tend waits
until a node is Ready before it goes on to the next, servers first, and stops when one
does not come back. Without it, all servers restart at once, and the API is away for
some seconds. There is one exception: when all servers are down, leave it out. The first
one can't start before a second does, and tend would wait for it forever.

`kubectl` is on the servers: `ssh -F ssh_config server-1 kubectl get nodes`. The API is
closed from outside. To use it with a `kubectl` on your machine, go through ssh:

```sh
(umask 077; ssh -F ssh_config server-1 cat /etc/rancher/k3s/k3s.yaml > secrets/kubeconfig)
ssh -F ssh_config -N -L 6443:127.0.0.1:6443 server-1    # leave it open, end it with Ctrl-C
KUBECONFIG=secrets/kubeconfig kubectl get nodes         # in another terminal
```

## Changes

Each ends with the three commands above. Terraform also says that `cluster.json` and
`ssh_config` "must be replaced": that is normal, read its droplet lines.

- **Upgrade k3s**: set `k3s_version` and `k3s_sha256` in `fleet.hcl`, one minor version
  at a time. Containers keep running while k3s restarts. For five nodes it took under
  two minutes, and the web server missed no request.
- **Change a setting**: `config.yaml` is in `server.hcl` and `agent.hcl`, under `tend/`.
- **Add a node**: add its line to `terraform/nodes.auto.tfvars`. Add servers two at a
  time, since etcd wants an odd number.

**Remove or replace a node**: tend moves no workloads, and the cluster keeps a node that
is gone, and its etcd member, until you delete it. Do this for one node at a time, and
run `kubectl` on a server that stays. For `server-1`:

1. If the node has `first = true` in `nodes.auto.tfvars`, give that to another server. The
   edit is enough for now.
2. `ssh -F ssh_config server-2 kubectl drain server-1 --ignore-daemonsets --delete-emptydir-data`
3. To replace it, `terraform -chdir=terraform apply -replace='digitalocean_droplet.node["server-1"]'`.
   To remove it, delete its line, then `terraform -chdir=terraform apply`.
4. `ssh -F ssh_config server-2 kubectl delete node server-1`. For a server, this also
   takes it out of etcd.
5. `tend apply -f fleet.hcl --parallel 1`, then `./verify`.

When `first` moves, the plan changes `join.yaml` on every node, to `cluster-init: true`
on the new first server. That restarts nothing and starts no new cluster: k3s reads it
only to join. If you forget step 4, tend says that `k3s.service` failed on the new
server: do it then, and apply again.

## Good to know

- Before you reboot a node, drain it, and `kubectl uncordon` it afterwards. Otherwise
  requests that go to its pods fail until it is back.
- The web server is `tend/server/web.yaml`, which k3s applies by itself. Take that file
  out of the config, and what it made stays in the cluster until you `kubectl delete` it.
- k3s writes snapshots of etcd twice a day, but to the servers' own disks. Copy them
  elsewhere if the cluster holds anything that you need.
- The internet reaches no workload: that takes a load balancer or an ingress.
