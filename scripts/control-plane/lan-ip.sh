#!/bin/bash
# Runs as root before every k3s start (ExecStartPre, installed by run.sh).
# Writes this node's current LAN address as k3s's advertise-address, so a new
# DHCP lease needs a restart, not an edit. The old value was fixed at install
# time: on 2026-12-24 alphapi came back as .32 instead of .84 and k3s kept
# dialling the dead address.
#
# advertise-address can't just be left out: k3s then defaults to
# node-external-ip, which here is the ISP's public address.
set -euo pipefail

DROPIN="${DROPIN:-/etc/rancher/k3s/config.yaml.d/20-lan-ip.yaml}"

# eth0 is `optional` in netplan, so network-online.target may not wait for DHCP.
LAN_IPV4=""
for _ in $(seq 1 60); do
    LAN_IPV4="$(ip -4 route get 1.1.1.1 2>/dev/null | sed -n 's/.* src \([0-9.]*\).*/\1/p' || true)"
    [ -n "${LAN_IPV4}" ] && break
    sleep 2
done

if ! [[ "${LAN_IPV4}" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then
    echo "no LAN address (got '${LAN_IPV4}'); leaving ${DROPIN} as it is" >&2
    exit 1
fi

mkdir -p "$(dirname "${DROPIN}")"
cat > "${DROPIN}" <<YAML
# Managed by lan-ip.sh -- rewritten on every k3s start. Do not hand-edit.
advertise-address: "${LAN_IPV4}"
YAML
echo "advertise-address: ${LAN_IPV4}"
