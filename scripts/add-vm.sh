#!/bin/bash
# usage: sudo ./add-vm.sh <name> <ovn-lport> <mac> <ip/prefix|dhcp> [gateway]
set -e

if [ $# -lt 4 ]; then
  echo "Usage: sudo $0 <name> <ovn-lport> <mac> <ip/prefix|dhcp> [gateway]" >&2
  exit 1
fi

NAME=$1
LPORT=$2
MAC=$3
IP=$4
GW=$5

ip netns add "$NAME"
ovs-vsctl add-port br-int "$NAME" -- set interface "$NAME" type=internal \
  external_ids:iface-id="$LPORT"
ip link set "$NAME" netns "$NAME"
ip netns exec "$NAME" ip link set lo up
ip netns exec "$NAME" ip link set "$NAME" address "$MAC" mtu 1400 up

if [ "$IP" != "dhcp" ]; then
  ip netns exec "$NAME" ip addr add "$IP" dev "$NAME"
  [ -n "$GW" ] && ip netns exec "$NAME" ip route add default via "$GW"
fi
