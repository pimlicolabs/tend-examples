# The machines of the cluster. After an edit: the three commands of README.md.
#
# Servers run the API and etcd, agents only workloads. Have 3 servers, or 5: etcd
# needs more than half of them up.
#
# "first" is one server: it starts the cluster, and later it is the one that new
# nodes ask to join. Before you replace or remove that server, give "first" to
# another one.

nodes = {
  server-1 = { role = "server", first = true }
  server-2 = { role = "server" }
  server-3 = { role = "server" }
  agent-1  = { role = "agent" }
  agent-2  = { role = "agent" }
}
