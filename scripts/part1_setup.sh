#!/bin/bash
# Part 1 - Install and connect OVN on central, host1, or host2
# Usage: sudo ./part1_setup.sh <central|host1|host2> [encap_ip] [central_ip]
set -e

NODE=${1:-}
if [ -z "$NODE" ]; then
  echo "Usage: sudo $0 <central|host1|host2> [encap_ip] [central_ip]" >&2
  exit 1
fi

case "$NODE" in
  central) DEFAULT_IP="192.168.56.10" ;;
  host1)   DEFAULT_IP="192.168.56.11" ;;
  host2)   DEFAULT_IP="192.168.56.12" ;;
  *)
    echo "Unknown node '$NODE'. Expected: central, host1, or host2." >&2
    exit 1
    ;;
esac

ENCAP_IP=${2:-$DEFAULT_IP}
CENTRAL_IP=${3:-192.168.56.10}

# Step 1.1 - Set hostname and install packages
if command -v hostnamectl >/dev/null 2>&1 && [ -d /run/systemd/system ]; then
  hostnamectl set-hostname "$NODE"
else
  hostname "$NODE" || true
fi

apt-get update -y
if [ "$NODE" = "central" ]; then
  DEBIAN_FRONTEND=noninteractive apt-get install -y \
    ovn-central ovn-host openvswitch-switch tcpdump iproute2 iputils-ping
else
  DEBIAN_FRONTEND=noninteractive apt-get install -y \
    ovn-host openvswitch-switch tcpdump curl netcat-openbsd isc-dhcp-client iproute2 iputils-ping
fi

# Step 1.2 - Open NB (6641) and SB (6642) databases on central
if [ "$NODE" = "central" ]; then
  ovn-nbctl set-connection ptcp:6641:0.0.0.0
  ovn-sbctl set-connection ptcp:6642:0.0.0.0
  echo "=== Listening OVN DB ports on central ==="
  ss -ltnp | grep -E '6641|6642' || true
fi

# Step 1.3 - Point chassis at SB DB and choose Geneve
ovs-vsctl set open_vswitch . \
  external_ids:ovn-remote="tcp:${CENTRAL_IP}:6642" \
  external_ids:ovn-encap-type=geneve \
  external_ids:ovn-encap-ip="$ENCAP_IP" \
  external_ids:system-id="$NODE"

if [ -d /run/systemd/system ]; then
  systemctl restart ovn-controller
else
  /usr/share/ovn/scripts/ovn-ctl restart_controller
fi

sleep 2

# Step 1.4 - Verify
echo "=== OVS state on $NODE ==="
ovs-vsctl show
if [ "$NODE" = "central" ]; then
  echo "=== OVN Southbound state ==="
  ovn-sbctl show
fi
