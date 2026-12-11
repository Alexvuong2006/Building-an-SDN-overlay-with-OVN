#!/bin/bash
# Build Part 2 + Part 3 logical and physical topology cleanly on each node
# Usage: sudo ./part2_3_topology.sh <central|host1|host2>
set -e

NODE=${1:-}
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [ -z "$NODE" ]; then
  echo "Usage: sudo $0 <central|host1|host2>" >&2
  exit 1
fi

ensure_vm() {
  local name=$1
  local lport=$2
  local mac=$3
  local ip=$4
  local gw=${5:-}

  if ! ip netns list | awk '{print $1}' | grep -Fxq "$name"; then
    if ovs-vsctl port-to-br "$name" >/dev/null 2>&1; then
      echo "Error: OVS port '$name' already exists without network namespace '$name'." >&2
      echo "Remove stale port first: sudo ovs-vsctl --if-exists del-port br-int $name" >&2
      return 1
    fi
    "$SCRIPT_DIR/add-vm.sh" "$name" "$lport" "$mac" "$ip" ${gw:+"$gw"}
    return 0
  fi

  local mismatches=()
  local br iface_id cur_mac cur_mtu

  br=$(ovs-vsctl port-to-br "$name" 2>/dev/null || true)
  if [ "$br" != "br-int" ]; then
    mismatches+=("ovs-bridge=${br:-missing} (expected br-int)")
  fi

  iface_id=$(ovs-vsctl --if-exists get interface "$name" external_ids:iface-id 2>/dev/null | tr -d '"' || true)
  if [ "$iface_id" != "$lport" ]; then
    mismatches+=("iface-id=${iface_id:-missing} (expected $lport)")
  fi

  if ! ip netns exec "$name" ip link show dev "$name" >/dev/null 2>&1; then
    mismatches+=("interface '$name' missing inside netns '$name'")
  else
    cur_mac=$(ip netns exec "$name" cat "/sys/class/net/$name/address" 2>/dev/null | tr '[:upper:]' '[:lower:]' || true)
    if [ "$cur_mac" != "$(echo "$mac" | tr '[:upper:]' '[:lower:]')" ]; then
      mismatches+=("mac=${cur_mac:-missing} (expected $mac)")
    fi

    cur_mtu=$(ip netns exec "$name" cat "/sys/class/net/$name/mtu" 2>/dev/null || true)
    if [ "$cur_mtu" != "1400" ]; then
      mismatches+=("mtu=${cur_mtu:-missing} (expected 1400)")
    fi

    if [ "$ip" != "dhcp" ]; then
      if ! ip netns exec "$name" ip -4 -o addr show dev "$name" 2>/dev/null | awk '{print $4}' | grep -Fxq "$ip"; then
        mismatches+=("ip missing $ip")
      fi
      if [ -n "$gw" ] && ! ip netns exec "$name" ip -4 route show default dev "$name" 2>/dev/null | grep -Eq "^default via ${gw}([[:space:]]|$)"; then
        mismatches+=("default route missing via $gw")
      fi
    fi
  fi

  if [ ${#mismatches[@]} -gt 0 ]; then
    echo "Error: existing namespace '$name' does not match expected config:" >&2
    printf '  - %s\n' "${mismatches[@]}" >&2
    echo "Clean up and re-run: sudo ip netns del $name && sudo ovs-vsctl --if-exists del-port br-int $name" >&2
    return 1
  fi

  ip netns exec "$name" ip link set lo up
  ip netns exec "$name" ip link set "$name" up
  echo "[reuse] '$name' already exists with expected config (lport=$lport, mac=$mac, ip=$ip${gw:+, gw=$gw})"
}

case "$NODE" in
  central)
    echo "=== [central] Declaring Part 2 logical switch ls1 ==="
    ovn-nbctl --may-exist ls-add ls1
    ovn-nbctl --may-exist lsp-add ls1 ls1-vm1
    ovn-nbctl lsp-set-addresses     ls1-vm1 "00:00:00:00:01:10 10.0.1.10"
    ovn-nbctl lsp-set-port-security ls1-vm1 "00:00:00:00:01:10 10.0.1.10"
    ovn-nbctl --may-exist lsp-add ls1 ls1-vm2
    ovn-nbctl lsp-set-addresses     ls1-vm2 "00:00:00:00:01:20 10.0.1.20"
    ovn-nbctl lsp-set-port-security ls1-vm2 "00:00:00:00:01:20 10.0.1.20"

    echo "=== [central] Declaring Part 3 logical switch ls2 and router lr1 ==="
    ovn-nbctl --may-exist ls-add ls2
    ovn-nbctl --may-exist lsp-add ls2 ls2-vm3
    ovn-nbctl lsp-set-addresses     ls2-vm3 "00:00:00:00:02:10 10.0.2.10"
    ovn-nbctl lsp-set-port-security ls2-vm3 "00:00:00:00:02:10 10.0.2.10"

    ovn-nbctl --may-exist lr-add lr1
    ovn-nbctl --may-exist lrp-add lr1 lr1-ls1 00:00:00:00:ff:01 10.0.1.1/24
    ovn-nbctl --may-exist lrp-add lr1 lr1-ls2 00:00:00:00:ff:02 10.0.2.1/24

    ovn-nbctl --may-exist lsp-add ls1 ls1-lr1 \
      -- lsp-set-type ls1-lr1 router \
      -- lsp-set-addresses ls1-lr1 router \
      -- lsp-set-options ls1-lr1 router-port=lr1-ls1

    ovn-nbctl --may-exist lsp-add ls2 ls2-lr1 \
      -- lsp-set-type ls2-lr1 router \
      -- lsp-set-addresses ls2-lr1 router \
      -- lsp-set-options ls2-lr1 router-port=lr1-ls2

    echo "=== [central] Creating simulated outside network br-ex ==="
    ovs-vsctl --may-exist add-br br-ex
    ovs-vsctl set open_vswitch . external_ids:ovn-bridge-mappings=physnet1:br-ex
    ip addr replace 172.16.0.1/24 dev br-ex
    ip link set br-ex up

    echo "=== [central] Declaring public switch, gateway port and default route ==="
    ovn-nbctl --may-exist ls-add public
    ovn-nbctl --may-exist lsp-add public public-localnet \
      -- lsp-set-type public-localnet localnet \
      -- lsp-set-addresses public-localnet unknown \
      -- lsp-set-options public-localnet network_name=physnet1

    ovn-nbctl --may-exist lrp-add lr1 lr1-public 00:00:00:00:ff:03 172.16.0.100/24
    ovn-nbctl lrp-set-gateway-chassis lr1-public central 10

    ovn-nbctl --may-exist lsp-add public public-lr1 \
      -- lsp-set-type public-lr1 router \
      -- lsp-set-addresses public-lr1 router \
      -- lsp-set-options public-lr1 router-port=lr1-public

    ovn-nbctl --may-exist lr-route-add lr1 0.0.0.0/0 172.16.0.1

    echo "=== [central] Configuring SNAT and DNAT (floating IP) ==="
    ovn-nbctl --may-exist lr-nat-add lr1 snat 172.16.0.100 10.0.0.0/16
    ovn-nbctl --may-exist lr-nat-add lr1 dnat_and_snat 172.16.0.110 10.0.1.10

    echo "=== [central] OVN Northbound summary ==="
    ovn-nbctl show
    ovn-nbctl lr-nat-list lr1
    ;;

  host1)
    echo "=== [host1] Ensuring workloads vm1 and vm3 ==="
    ensure_vm vm1 ls1-vm1 00:00:00:00:01:10 10.0.1.10/24 10.0.1.1
    ensure_vm vm3 ls2-vm3 00:00:00:00:02:10 10.0.2.10/24 10.0.2.1
    ;;

  host2)
    echo "=== [host2] Ensuring workload vm2 ==="
    ensure_vm vm2 ls1-vm2 00:00:00:00:01:20 10.0.1.20/24 10.0.1.1
    ;;

  *)
    echo "Unknown node '$NODE'. Expected: central, host1, or host2." >&2
    exit 1
    ;;
esac
