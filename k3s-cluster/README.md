# k3s cluster

A Kubernetes cluster at DigitalOcean: three [k3s](https://k3s.io) servers with embedded
etcd and two agents, in a network of their own. Terraform makes the machines and the
cluster's token. tend configures the hosts: the k3s binary, its settings and its
service. It deploys nothing to Kubernetes, but for one small web server that shows that
the cluster works.

`nodes.auto.tfvars` lists the machines. Terraform writes what tend needs of them to
`cluster.json`. `fleet.hcl` reads that, and says what runs where and which k3s release.
After any edit:

```sh
terraform apply                         # droplets, network, token, cluster.json
tend apply -f fleet.hcl --parallel 1    # k3s, one node after the other
./verify                                # is it well, and closed from outside?
```

The first time takes about two minutes in Terraform (most of it the first boot), about two in
tend and a few seconds in `verify`. The five droplets (`s-2vcpu-2gb`) cost about $3.20
a day, until `terraform destroy`.

- First time: `terraform init`, with a DigitalOcean token in `DIGITALOCEAN_TOKEN`, and
  tend as the README one level up says. Terraform puts an ssh key of your account on the
  machines: name it and its private half with
  `ssh_key = { name = "...", file = "~/.ssh/..." }` in `nodes.auto.tfvars`.
- **Keep `--parallel 1`.** A changed release or setting restarts k3s. With it, tend waits
  until a node is Ready before it goes on to the next, servers first, and stops when one
  does not come back. Without it, all servers restart at once, and the API is away for
  some seconds.
- `kubectl` is on the servers: `ssh -F ssh_config server-1 kubectl get nodes`. The API
  is closed from outside. To use it from your machine, copy the kubeconfig, then leave a
  tunnel open:

  ```sh
  (umask 077; ssh -F ssh_config server-1 cat /etc/rancher/k3s/k3s.yaml > secrets/kubeconfig)
  ssh -F ssh_config -N -L 6443:127.0.0.1:6443 server-1
  KUBECONFIG=secrets/kubeconfig kubectl get nodes    # in another terminal
  ```

- `secrets/token` lets whoever has it add a server. It and the Terraform state stay out
  of git: keep this directory 0700.

## Changes

**Upgrade k3s**: set `k3s_version` and `k3s_sha256` in `fleet.hcl`, then `tend apply`. Go
one minor version at a time. Containers keep running while k3s restarts: an upgrade of
the five nodes took under two minutes, and the web server missed no request.

**Change a setting**: edit `config.yaml` in `tend/server/server.hcl` or
`tend/agent/agent.hcl`, then `tend apply`.

**Add a node**: add a line to `nodes.auto.tfvars`, then the three commands. Add servers
two at a time: etcd wants an odd number.

**Remove or replace a node**: here tend ends. It configures hosts. It does not move
workloads, and Kubernetes keeps a node that is gone, and its etcd member, until you
delete it. So this takes four steps, with `server-3` as the example:

1. If the node has `first = true` in `nodes.auto.tfvars`, give that to another server.
2. `ssh -F ssh_config server-1 kubectl drain server-3 --ignore-daemonsets --delete-emptydir-data`
3. To remove it, delete its line and run `terraform apply`. To replace it:
   `terraform apply -replace='digitalocean_droplet.node["server-3"]'`
4. `ssh -F ssh_config server-1 kubectl delete node server-3`, which also takes a server
   out of etcd. Then `tend apply` and `./verify`.

Run `kubectl` on a server that stays. One server at a time: with two of three gone, etcd
stops. Without step 4, a new server of the same name can't join, and the apply says that
`k3s.service` failed: do step 4 and apply again.

## Good to know

- Before you reboot a node, drain it, and `kubectl uncordon` it afterwards. Without that,
  requests that go to its pods fail until it is back.
- The web server is `tend/server/web.yaml`, which k3s applies by itself. Take the file
  out of the config, and what it made stays in the cluster until you `kubectl delete` it.
- Backups: k3s writes etcd snapshots twice a day, to the servers' own disks. Copy them
  elsewhere if the cluster holds anything that you need.
- Nothing here lets the internet reach a workload: add a load balancer or an ingress.
- The end: `terraform destroy && rm -rf terraform.tfstate* known_hosts secrets`
