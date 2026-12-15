#!/usr/bin/env bash
set -euo pipefail

# Run on central after Part 3.
nb=(ovn-nbctl --timeout=20)
source_match='inport == "ls1-vm2" && ip4.dst == 10.0.2.10 && tcp.dst == 2222'

case "${1:-}" in
  setup)
    port_group=$("${nb[@]}" --bare --columns=_uuid find Port_Group name=pg_web)
    if [[ -n "$port_group" ]]; then
      group_command=(pg-set-ports pg_web ls2-vm3)
    else
      group_command=(pg-add pg_web ls2-vm3)
    fi

    "${nb[@]}" "${group_command[@]}" \
      -- --may-exist --log --severity=warning --name=web-deny \
        acl-add pg_web to-lport 1000 'outport == @pg_web && ip4' drop \
      -- --may-exist acl-add pg_web to-lport 1001 \
        'outport == @pg_web && ip4 && tcp.dst == 80' allow-related \
      -- --may-exist acl-add pg_web to-lport 1001 \
        'outport == @pg_web && ip4 && icmp4 && ip4.src == 10.0.1.10' allow-related
    "${nb[@]}" acl-list pg_web
    ;;
  source-on)
    "${nb[@]}" --may-exist --log --severity=warning --name=vm2-deny-2222 \
      acl-add ls1 from-lport 1100 "$source_match" drop
    "${nb[@]}" acl-list ls1
    ;;
  source-off)
    "${nb[@]}" acl-del ls1 from-lport 1100 "$source_match"
    "${nb[@]}" acl-list ls1
    ;;
  *)
    printf 'Usage: sudo bash %s {setup|source-on|source-off}\n' "$0" >&2
    exit 2
    ;;
esac

"${nb[@]}" --wait=hv sync
