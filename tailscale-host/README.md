# Host with Tailscale

A DigitalOcean droplet that joins your [Tailscale](https://tailscale.com) network, the
tailnet, by itself. Your other devices reach everything on it by its name, and the internet
reaches only ssh. One droplet as it is, and as many as you put in the list.

- `terraform/`, Terraform's: the machine and its firewall, and `hosts.auto.tfvars`, the list
  of hosts. It writes `hosts.json` and `ssh_config`.
- `fleet.hcl`, tend's: which hosts there are. It reads `hosts.json`.
- `tend/host/tailscale.hcl`, tend's: the package, the service and the login.
- `verify`, a script: is the host in the tailnet, and closed from outside?

## First time

1. Get tend as the README one level up says, and Terraform and `jq`. Set `DIGITALOCEAN_TOKEN`.
2. In `terraform/hosts.auto.tfvars`, set `ssh_key` to an ssh key that your DigitalOcean
   account has, and its private half on your machine.
3. Give your tailnet a tag for servers, in its
   [policy file](https://console.tailscale.com/admin/acls):
   `"tagOwners": { "tag:server": ["autogroup:admin"] }`. The login of a host with a tag does
   not expire. Without one, the host drops out of the tailnet after 180 days.
4. [Make an auth key](https://console.tailscale.com/admin/settings/keys) with that tag, and
   "Pre-approved" if your tailnet approves devices. For more than one host, make it
   "Reusable". Put it in `secrets/authkey`:

   ```sh
   (umask 077; mkdir -p secrets; cat > secrets/authkey)    # paste, Enter, Ctrl-D
   ```

5. `terraform -chdir=terraform init`

## Run it

The first time and after every edit:

```sh
terraform -chdir=terraform apply    # droplet, firewall, hosts.json
tend apply -f fleet.hcl             # Tailscale
./verify
```

The first time takes about three minutes in Terraform, half a minute in tend and some
seconds in `verify`. Then, from a device in the tailnet that has the ssh key:
`ssh root@host-1`. The droplet costs about $0.20 a day.

The end: `terraform -chdir=terraform destroy && rm -rf terraform/terraform.tfstate* known_hosts secrets`.
Then remove the host from [the list of machines](https://console.tailscale.com/admin/machines),
where it stays as offline.

## Changes

- **Add a host**: add its line to `terraform/hosts.auto.tfvars`. An auth key works for at
  most 90 days, and one that is not reusable for one host. So put a new one in
  `secrets/authkey` if you need to: hosts that are in the tailnet stay there.
- **Replace a host**: first remove the old one from the list of machines. Otherwise the new
  one is called `host-1-1`, and `verify` says so. It needs a key that works, as above.
- **Upgrade Tailscale**: set `version` in `tend/host/tailscale.hcl`. The host stays logged
  in, and connections through the tailnet pause while Tailscale restarts.

## Good to know

- The next `tend apply` logs a host in again that was logged out or stopped by hand. If its
  key no longer works, the apply fails with Tailscale's own words.
- A service that you add is for the tailnet only: the cloud firewall lets nobody else in.
  Which devices reach it is up to your tailnet's policy. The default one lets all of them.
- ssh stays open to the internet, with keys only, because tend comes in that way.
- `verify` tries ssh through the tailnet only from a machine that is in it.
- Not covered: Tailscale SSH, subnet routers and exit nodes.
- The auth key is also on the host, in `/etc/tailscale-authkey` and in tend's state, where
  only root can read it. One that is not reusable is worth nothing after the login.
