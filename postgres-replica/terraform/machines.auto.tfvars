# The database machines, and which of them is the primary. The others are its
# replicas. After an edit of the list:
#   terraform -chdir=terraform apply
#   tend apply -f fleet.hcl --provider postgres=../bin/postgres
#
# Another primary takes more than an edit: see "Another primary" in the README.

machines = ["pg-1", "pg-2"]
primary  = "pg-1"

# An ssh key of your DigitalOcean account. Its private half is ~/.ssh/<name>.
ssh_key = "tend-sandbox"
