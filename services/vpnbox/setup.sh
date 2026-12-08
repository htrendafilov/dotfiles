#!/bin/bash
# Host side (mini): create/start the vpnbox VM and (re)provision it. Idempotent.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$HOME/vpnbox/downloads"; chmod 700 "$HOME/vpnbox"
limactl list -q | grep -qx vpnbox || limactl create --tty=false --name vpnbox "$HERE/vpnbox.yaml"
[ "$(limactl list vpnbox --format '{{.Status}}')" = Running ] || limactl start --tty=false vpnbox
L="limactl shell --workdir / vpnbox"
tar -C "$HERE/guest" -cf - . | $L sudo sh -c 'rm -rf /tmp/vpnbox-guest && mkdir -p /tmp/vpnbox-guest && tar -xf - -C /tmp/vpnbox-guest'
$L sudo env VPNBOX_USER="$($L id -un)" bash /tmp/vpnbox-guest/provision.sh
if $L sudo test -f /root/vpnbox-qbt-login.txt; then
  (umask 077; $L sudo cat /root/vpnbox-qbt-login.txt > "$HOME/vpnbox/qbittorrent-initial-login.txt")
  $L sudo rm -f /root/vpnbox-qbt-login.txt
  echo "qBittorrent login saved to ~/vpnbox/qbittorrent-initial-login.txt"
fi
[ -f "$HOME/vpnbox/awg0.conf" ] && bash "$HERE/bin/vpnbox-load-config" || echo "No ~/vpnbox/awg0.conf yet -> later run: vpnbox-load-config"
