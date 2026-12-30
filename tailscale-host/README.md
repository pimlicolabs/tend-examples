# Host with Tailscale

A DigitalOcean droplet that joins your [Tailscale](https://tailscale.com) network, the
tailnet, by itself. Your other devices reach everything on it by its name, and the internet
reaches only ssh. One droplet as it is, and as many as you put in the list.

- `terraform/`, Terraform's: the machine and its firewall, and `hosts.auto.tfvars`, the list
  of hosts. It writes `hosts.json` and `ssh_config`.
- `fleet.hcl`, tend's: which hosts there are. It reads `hosts.json`.
- `tend/tailscale.hcl`, tend's: the package, the service and the login.
- `verify`, a script: is the host in the tailnet, and closed from outside?

## First time

1. [Install tend and the other tools](../README.md#before-you-start) and set
   `DIGITALOCEAN_TOKEN`. Use a build of tend with `ephemeral()` support. Version 0.5.0
   predates this feature.
2. In `terraform/hosts.auto.tfvars`, set `ssh_key` to an ssh key that your DigitalOcean
   account has, and its private half on your machine.
3. Give your tailnet a tag for servers, in its
   [policy file](https://console.tailscale.com/admin/acls):
   `"tagOwners": { "tag:server": ["autogroup:admin"] }`. The login of a host with a tag does
   not expire. Without one, the host drops out of the tailnet after 180 days.
4. [Make an auth key](https://console.tailscale.com/admin/settings/keys) with that tag, and
   "Pre-approved" if your tailnet approves devices. For more than one host, make it
   "Reusable". Keep the key in your password manager until the login below.
5. `terraform -chdir=terraform init`

## Run it

Run these commands in Bash or Zsh. When `read` waits, paste the key and press Enter.
For hosts already logged in, skip `read` and run plain `tend apply -f fleet.hcl`.

```bash
terraform -chdir=terraform apply    # droplet, firewall, hosts.json
read -rs TS_AUTHKEY
TS_AUTHKEY="$TS_AUTHKEY" tend apply -f fleet.hcl
unset TS_AUTHKEY
./verify
```

The first time takes about three minutes in Terraform, half a minute in tend and some
seconds in `verify`. Then, from a device in the tailnet that has the ssh key:
`ssh root@host-1`. The droplet costs about $0.20 a day.

To finish, run `terraform -chdir=terraform destroy && rm -rf terraform/terraform.tfstate* known_hosts`.
Then remove the host from [the list of machines](https://console.tailscale.com/admin/machines),
where it stays as offline.

## Changes

- **Add a host**: add its line to `terraform/hosts.auto.tfvars`. An auth key works for at
  most 90 days. Supply a fresh key if the old one expired or you used it for a single
  login. Hosts that are already in the tailnet stay there.
- **Replace a host**: first remove the old one from the list of machines. Otherwise the new
  one is called `host-1-1`, and `verify` says so. It needs a key that works, as above.
- **Upgrade Tailscale**: set `version` in `tend/tailscale.hcl`. The host stays logged
  in, and connections through the tailnet pause while Tailscale restarts.

## Good to know

- Only `tailscale up` needs the key. tend sends it on standard input when the host needs
  to log in, including after a manual logout. Plans and state keep no copy of the key.
- If login fails, tend hides the command's output. On a private terminal you can add
  `--show-sensitive` to the apply to read it. The output may contain secrets.
- A service that you add is for the tailnet only: the cloud firewall lets nobody else in.
  Which devices reach it is up to your tailnet's policy. The default one lets all of them.
- ssh stays open to the internet, with keys only, because tend comes in that way.
- `verify` tries ssh through the tailnet only from a machine that is in it.
- Not covered: Tailscale SSH, subnet routers and exit nodes.
- If you ran the old example, revoke its key and remove the local `secrets/authkey`.
  Older copies of tend's state can still contain it.
