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
    echo "=== [host1] Creating workloads vm1 and vm3 ==="
    "$SCRIPT_DIR/add-vm.sh" vm1 ls1-vm1 00:00:00:00:01:10 10.0.1.10/24 10.0.1.1
    "$SCRIPT_DIR/add-vm.sh" vm3 ls2-vm3 00:00:00:00:02:10 10.0.2.10/24 10.0.2.1
    ;;

  host2)
    echo "=== [host2] Creating workload vm2 ==="
    "$SCRIPT_DIR/add-vm.sh" vm2 ls1-vm2 00:00:00:00:01:20 10.0.1.20/24 10.0.1.1
    ;;

  *)
    echo "Unknown node '$NODE'. Expected: central, host1, or host2." >&2
    exit 1
    ;;
esac
