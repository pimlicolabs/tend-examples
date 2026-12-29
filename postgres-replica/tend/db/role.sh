#!/bin/bash
# Fails when this server is not the $ROLE that the list says. standby.signal is what makes
# a server a replica. postmaster.opts is there once it has been started: a cluster
# without it is new and holds nothing.
if [ -e "$DATA/standby.signal" ]; then is=replica
elif [ -e "$DATA/postmaster.opts" ]; then is=primary
else exit 0
fi
[ "$is" = "$ROLE" ] && exit 0
echo "This server is a $is, and the list says $ROLE. See \"Another primary\" in the README."
exit 1
