#!/usr/bin/env bash
set -euo pipefail

# Run on central after Part 3. The namespace and web servers run on the hosts.
nb=(ovn-nbctl --timeout=20)

case "${1:-}" in
  dhcp)
    "${nb[@]}" --may-exist lsp-add ls2 ls2-vm4 \
      -- lsp-set-addresses ls2-vm4 '00:00:00:00:02:20 10.0.2.20' \
      -- lsp-set-port-security ls2-vm4 '00:00:00:00:02:20 10.0.2.20'

    binding=$("${nb[@]}" lsp-get-dhcpv4-options ls2-vm4)
    if [[ -z "$binding" ]]; then
      "${nb[@]}" --id=@vm4_dhcp create DHCP_Options 'cidr="10.0.2.0/24"' \
        'options:lease_time="3600"' 'options:router="10.0.2.1"' \
        'options:server_id="10.0.2.1"' 'options:server_mac="00:00:00:00:ff:02"' \
        -- set Logical_Switch_Port ls2-vm4 dhcpv4_options=@vm4_dhcp
      binding=$("${nb[@]}" lsp-get-dhcpv4-options ls2-vm4)
    fi

    printf 'DHCPv4 for ls2-vm4: %s\n' "$binding"
    "${nb[@]}" dhcp-options-get-options "${binding%% *}"
    ;;
  lb)
    "${nb[@]}" --may-exist lb-add lb-web 10.0.100.100:80 \
      '10.0.1.10:80,10.0.1.20:80' tcp \
      -- --may-exist ls-lb-add ls2 lb-web
    "${nb[@]}" ls-lb-list ls2
    ;;
  *)
    printf 'Usage: sudo bash %s {dhcp|lb}\n' "$0" >&2
    exit 2
    ;;
esac

"${nb[@]}" --wait=hv sync
