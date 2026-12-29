# The machines. After an edit: the three commands of README.md. A name is the droplet's,
# and the host's in your tailnet. For more than one, the auth key has to be reusable.

hosts = {
  host-1 = {}
  # host-2 = { region = "nyc3", size = "s-2vcpu-2gb" }
}

# The key that Terraform puts on the machines, by its name at DigitalOcean, and its
# private half here.
ssh_key = { name = "tend-sandbox", file = "~/.ssh/tend-sandbox" }
