#!/bin/bash
# Guest provisioning for vpnbox (run as root by ../setup.sh). Idempotent.
# Installs everything BEFORE the kill switch is active; later runs open the
# maintenance hole for apt and close it again at the end.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
SRC=${SRC:-/tmp/vpnbox-guest}
U=${VPNBOX_USER:?}
UHOME=$(getent passwd "$U" | cut -d: -f6)

if nft list table inet vpnbox >/dev/null 2>&1; then "$SRC/vpnbox-maintenance" on; REARM=1; else REARM=0; fi

# ---- packages ----
cloud-init status --wait >/dev/null 2>&1 || true
echo 'DPkg::Lock::Timeout "900";' > /etc/apt/apt.conf.d/99vpnbox-lock
apt-get update -qq
apt-get install -y -qq software-properties-common nftables qbittorrent-nox curl dnsutils jq \
  dkms "linux-headers-$(uname -r)" linux-headers-generic python3 >/dev/null
if ! grep -rqs amnezia /etc/apt/sources.list.d/; then add-apt-repository -y ppa:amnezia/ppa >/dev/null; apt-get update -qq; fi
apt-get install -y -qq amneziawg amneziawg-tools >/dev/null
if modprobe amneziawg 2>/dev/null; then echo "amneziawg kernel module: OK"; else echo "amneziawg kernel module FAILED"; exit 1; fi
echo amneziawg > /etc/modules-load.d/amneziawg.conf
mkdir -p /etc/amnezia/amneziawg; chmod 700 /etc/amnezia/amneziawg

# ---- DNS: never via Lima's resolver; only the tunnel's DNS (set by awg-quick) ----
mkdir -p /etc/systemd/network/10-netplan-eth0.network.d /etc/systemd/resolved.conf.d
cat > /etc/systemd/network/10-netplan-eth0.network.d/vpnbox.conf <<'X'
[Network]
DNSDefaultRoute=false
MulticastDNS=no
LLMNR=no
[DHCPv4]
UseDNS=false
UseDomains=false
[IPv6AcceptRA]
UseDNS=false
X
cat > /etc/systemd/resolved.conf.d/vpnbox.conf <<'X'
[Resolve]
FallbackDNS=
MulticastDNS=no
LLMNR=no
X

# ---- kill switch ----
install -m 755 "$SRC/vpnbox-apply-config" "$SRC/vpnbox-maintenance" /usr/local/sbin/
install -m 644 "$SRC/nftables.conf" /etc/nftables.conf
mkdir -p /etc/vpnbox
[ -f /etc/vpnbox/endpoint.nft ] || echo '# no VPN endpoint yet (vpnbox-load-config fills this)' > /etc/vpnbox/endpoint.nft
systemctl enable nftables >/dev/null 2>&1

# ---- qBittorrent (runs as the Lima user so it can write the virtiofs mount) ----
CFG="$UHOME/.config/qBittorrent/qBittorrent.conf"
if [ ! -f "$CFG" ] || ! grep -q 'Password_PBKDF2' "$CFG"; then
  install -d -o "$U" -m 700 "$UHOME/.config" "$UHOME/.config/qBittorrent"
  python3 - "$CFG" /root/vpnbox-qbt-login.txt <<'PY'
import base64, hashlib, os, secrets, sys
cfg, out = sys.argv[1], sys.argv[2]
pw = secrets.token_urlsafe(18)
salt = os.urandom(16)
key = hashlib.pbkdf2_hmac("sha512", pw.encode(), salt, 100000, 64)
h = "@ByteArray(%s:%s)" % (base64.b64encode(salt).decode(), base64.b64encode(key).decode())
open(cfg, "w").write(f"""[LegalNotice]
Accepted=true

[BitTorrent]
Session\\DefaultSavePath=/mnt/downloads
Session\\TempPath=/mnt/downloads/.incomplete
Session\\TempPathEnabled=true
Session\\Interface=awg0
Session\\InterfaceName=awg0
Session\\InterfaceAddress=
Session\\LSDEnabled=false

[Network]
PortForwardingEnabled=false

[Preferences]
Connection\\UPnP=false
Downloads\\SavePath=/mnt/downloads
General\\Locale=en
WebUI\\Address=127.0.0.1
WebUI\\Port=8080
WebUI\\Username=admin
WebUI\\Password_PBKDF2="{h}"
WebUI\\LocalHostAuth=true
WebUI\\CSRFProtection=true
WebUI\\UPnP=false
""")
old = os.umask(0o077)
open(out, "w").write(f"qBittorrent Web UI (vpnbox): http://127.0.0.1:8080\nusername: admin\npassword: {pw}\n")
os.umask(old)
PY
  chown "$U" "$CFG"; chmod 600 "$CFG"
fi
mkdir -p /etc/systemd/system/qbittorrent-nox@.service.d
cat > /etc/systemd/system/qbittorrent-nox@.service.d/vpnbox.conf <<'X'
[Unit]
After=network-online.target awg-quick@awg0.service
Wants=network-online.target
RequiresMountsFor=/mnt/downloads
[Service]
UMask=0002
Restart=on-failure
X
systemctl daemon-reload
systemctl enable "qbittorrent-nox@$U" >/dev/null 2>&1
systemctl restart "qbittorrent-nox@$U"
systemctl restart systemd-resolved
# Apply DNS policy at runtime (drop-in takes over at next boot; a networkd
# reconfigure would drop Lima's ssh session).
networkctl reload || true
resolvectl dns eth0 '' ; resolvectl domain eth0 '' ; resolvectl default-route eth0 no ; resolvectl mdns eth0 no ; resolvectl llmnr eth0 no

# ---- arm the kill switch ----
nft -f /etc/nftables.conf
[ -f /etc/amnezia/amneziawg/awg0.conf ] && /usr/local/sbin/vpnbox-apply-config || true
echo "provision done (rearm=$REARM)"

# Keep systemd-networkd from deleting the awg-quick policy routing rules (DHCP renew / reload)
mkdir -p /etc/systemd/networkd.conf.d
printf "[Network]\nManageForeignRoutingPolicyRules=no\nManageForeignRoutes=no\n" > /etc/systemd/networkd.conf.d/10-keep-awg.conf
systemctl restart systemd-networkd || true
