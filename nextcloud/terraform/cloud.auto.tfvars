# The apps and the users of this Nextcloud. After an edit:
#   terraform -chdir=terraform apply && tend apply -f fleet.hcl --provider postgres=../bin/postgres
# Its version is in tend/cloud/nextcloud.hcl.

# Which apps are on and off. An app that is in neither list stays as it is. One that
# does not come with Nextcloud needs its release in tend/cloud/apps.hcl too.
apps = {
  on  = ["admin_audit", "calendar", "contacts", "weather_status"]
  off = ["app_api", "firstrunwizard", "survey_client", "files_external"]
}

# Examples: put your own here. The group "admin" makes an administrator, and the user
# "admin" is one anyway. Everybody here gets an account, with this name and with the
# password in secrets/users/<user>: later they change both in the browser. Who leaves the
# list can no longer log in, and their files stay: see the README.
users = {
  alice = { name = "Alice Example", groups = ["family"] }
  bob   = { name = "Bob Example", groups = ["family"] }
}

# The name in the browser. Without one it is <address>.sslip.io, which leads to the
# address in it. A name of your own needs an A record for the droplet's address.
# domain = "cloud.example.com"

# An ssh key of your DigitalOcean account. Its private half is ~/.ssh/<name>.
ssh_key = "tend-sandbox"
