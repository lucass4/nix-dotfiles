#!/bin/bash
set -euo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin LC_ALL=C

expected_pf=$1
expected_exports=$2
shift 2

alf=/usr/libexec/ApplicationFirewall/socketfilterfw
pf=/sbin/pfctl
rpc_apps=(/sbin/nfsd /usr/sbin/rpcbind /usr/sbin/rpc.lockd)

restore_block_all() {
    local result=$?
    if (( result != 0 )); then
        "$alf" --setblockall on >&2 || true
        "$alf" --setglobalstate on >&2 || true
        if ! "$alf" --getglobalstate | grep -F '(State = 2)' >/dev/null; then
            echo 'Could not verify Block All after an NFS firewall check failed.' >&2
        fi
        echo 'NFS application firewall prerequisite failed.' >&2
    fi
}
trap restore_block_all EXIT
trap 'exit 1' HUP INT TERM

node_addresses=$(printf '%s\n' "$@" | sort)
verify_pf() {
    local info root_rules expected_rules live_rules live_nodes
    cmp -s "$expected_pf" /etc/pf.conf || return 1
    cmp -s "$expected_exports" /etc/exports || return 1

    info=$("$pf" -s info) || return 1
    grep -q '^Status: Enabled' <<<"$info" || return 1

    root_rules=$("$pf" -s rules | awk '/^(anchor|block|pass|match) /') || return 1
    [[ "$root_rules" == 'anchor "local.media-nfs" quick all
anchor "com.apple/*" all
anchor "com.privateinternetaccess.vpn/*" all' ]] || return 1

    expected_rules=$("$pf" -vnf "$expected_pf" 2>/dev/null |
        awk '/^[[:space:]]*block drop/ {sub(/^[[:space:]]*/, ""); print}' | sort) || return 1
    live_rules=$("$pf" -a local.media-nfs -s rules | sort) || return 1
    [[ -n "$expected_rules" && "$live_rules" == "$expected_rules" ]] || return 1

    live_nodes=$("$pf" -t media_nodes -T show | awk 'NF {print $1}' | sort) || return 1
    [[ -n "$node_addresses" && "$live_nodes" == "$node_addresses" ]]
}

# Apple and PIA own the active PF ruleset. This job only inspects it.
verify_pf
firewall_state=$("$alf" --getglobalstate)
case "$firewall_state" in
    *'(State = 1)'*|*'(State = 2)'*) ;;
    *) echo 'The macOS application firewall is disabled or its state is unknown.' >&2; exit 1 ;;
esac

for app in "${rpc_apps[@]}"; do
    app_state=$("$alf" --getappblocked "$app")
    if [[ "$app_state" != *'is permitted.' ]]; then
        "$alf" --unblockapp "$app"
        "$alf" --getappblocked "$app" | grep -F 'is permitted.' >/dev/null
    fi
done

block_state=$("$alf" --getblockall)
case "$block_state" in
    *'blocking all non-essential incoming connections'*)
        verify_pf
        "$alf" --setblockall off
        ;;
    *'block all state set to disabled'*) ;;
    *) echo 'Unknown Block All state.' >&2; exit 1 ;;
esac
"$alf" --getglobalstate | grep -F '(State = 1)' >/dev/null
verify_pf
