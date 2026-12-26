#!/bin/bash
# Made by tend, which asks this before and after it starts k3s. It changes nothing.
#
#   k3s-node may-start         may k3s start here for the first time?
#   k3s-node ready             does k3s run, and is the node Ready?
#   k3s-node <either> --wait   ask for up to 5 minutes, until it is so

kubeconfig=/var/lib/rancher/k3s/agent/kubelet.kubeconfig # there once k3s has run here

server_answers() { curl -ks -m 3 -o /dev/null "https://$1:6443/ping"; }

# JOIN is the address of the first server, or empty on that server. OTHERS are the
# addresses of the other servers.
may-start() {
  [ -e $kubeconfig ] && return
  if [ -n "$JOIN" ]; then
    server_answers "$JOIN" # k3s gives up when it can't reach it
    return
  fi
  # An empty first server starts a new cluster. It must not when one runs already, as
  # it does after this server's droplet was replaced.
  for ip in $OTHERS; do
    if server_answers "$ip"; then
      echo 'The other servers run a cluster already: in terraform/nodes.auto.tfvars, give "first" to one of them.' >&2
      exit 1
    fi
  done
}

# RELEASE is the one that fleet.hcl names. When only one of k3s_version and k3s_sha256
# was changed there, the download fails before this: here is a second look.
ready() {
  if [ -n "$RELEASE" ] && [[ "$(k3s --version)" != "k3s version $RELEASE "* ]]; then
    echo "k3s is not $RELEASE: k3s_sha256 in fleet.hcl is that of another release" >&2
    exit 1
  fi
  curl -sf -m 5 -o /dev/null http://127.0.0.1:10248/healthz && # the kubelet
    [ "$(k3s kubectl --kubeconfig $kubeconfig get node "$(hostname)" --request-timeout 5s \
      -o 'jsonpath={.status.conditions[?(@.type=="Ready")].status}' 2>/dev/null)" = True ]
}

case $1 in may-start | ready) ;; *) sed -n '4,6s/^# \?//p' "$0" >&2; exit 2 ;; esac
"$1" && exit
[ "$2" = --wait ] || exit 1
until [ $SECONDS -ge 300 ]; do
  sleep 2
  "$1" && exit
done
echo "$(hostname): not \"$1\" after 5 minutes. See: journalctl -u k3s" >&2
exit 1
