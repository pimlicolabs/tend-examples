# Which hosts there are. Their names are in hosts.json, which Terraform writes from
# terraform/hosts.auto.tfvars. Every host gets the same: Tailscale.

group "all" {
  config      = ["./tend/host"]
  ssh_options = ["-F", "ssh_config"]
}

hosts {
  for_each = jsondecode(file("hosts.json")).hosts
}
