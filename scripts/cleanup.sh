#!/bin/bash
# Cleanup OVN lab resources on central, host1, or host2
# Usage: sudo ./cleanup.sh <central|host1|host2>
set -e

NODE=${1:-}
if [ -z "$NODE" ]; then
  echo "Usage: sudo $0 <central|host1|host2>" >&2
  exit 1
fi

case "$NODE" in
  host1)
    for v in vm1 vm3; do
      ip netns del "$v" 2>/dev/null || true
      ovs-vsctl --if-exists del-port br-int "$v"
    done
    ;;

  host2)
    for v in vm2 vm4; do
      ip netns del "$v" 2>/dev/null || true
      ovs-vsctl --if-exists del-port br-int "$v"
    done
    ;;

  central)
    ovn-nbctl --if-exists lb-del lb-web
    ovn-nbctl pg-del pg_web 2>/dev/null || true
    for u in $(ovn-nbctl --bare --columns=_uuid list DHCP_Options); do
      ovn-nbctl dhcp-options-del "$u"
    done
    ovn-nbctl --if-exists lr-del lr1
    ovn-nbctl --if-exists ls-del ls1 -- --if-exists ls-del ls2 -- --if-exists ls-del public
    ovs-vsctl --if-exists del-br br-ex
    ;;

  *)
    echo "Unknown node '$NODE'. Expected: central, host1, or host2." >&2
    exit 1
    ;;
esac

echo "Cleanup completed on $NODE."
