# The machines and the clients of the mesh. After an edit:
#   terraform -chdir=terraform apply && tend apply -f fleet.hcl --provider postgres=../bin/postgres
#
# A number is the last part of the mesh address: 1 is 10.77.0.1. It is unique
# over both lists and stays with its machine: never renumber, only add or remove.

# The ssh key that opens the droplets: its name at DigitalOcean, and its private half here.
ssh_key = { name = "tend-sandbox", file = "~/.ssh/tend-sandbox" }

nodes = {
  mesh-1 = { number = 1, groups = ["db"] }
  mesh-2 = { number = 2, groups = ["monitoring"] }
  mesh-3 = { number = 3 }
  mesh-4 = { number = 4, region = "ams3" }
  mesh-5 = { number = 5, region = "sfo3" }
}

# Each gets a WireGuard config in secrets/<name>.conf. One config is one device.
clients = {
  laptop  = 200
  standin = 201 # the container that ./verify starts on this machine
}
