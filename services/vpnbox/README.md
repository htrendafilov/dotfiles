# vpnbox – Linux VM behind AmneziaWG

Ubuntu 24.04 arm64 VM (Lima, `vmType: vz`, 4 vCPU / 8 GiB / 100 GiB) on HridisMini.
The mini itself has no VPN; **everything inside the VM leaves only through AmneziaWG**.

## Design
- **Network:** Lima user-mode NAT only (guest `192.168.5.15`, host gateway `192.168.5.2`).
  No bridged/vzNAT network, so nothing on the LAN can reach the VM. Management is
  `limactl shell vpnbox` (ssh on a 127.0.0.1-only port + guest agent over vsock).
- **Mounts:** no home mount. Only `~/vpnbox/downloads` → `/mnt/downloads` (rw).
  The VPN config is *copied* into the guest (`vpnbox-load-config`), not mounted:
  the guest never sees anything else from the mini.
- **Kill switch:** `guest/nftables.conf` → `/etc/nftables.conf`, loaded by
  `nftables.service` before `network-pre.target`. Policy drop in/out/forward. Allowed:
  loopback, established, everything on `awg0`, UDP to the VPN endpoint only
  (`/etc/vpnbox/endpoint.nft`, generated from the config's `Endpoint`), ssh from the
  Lima host, DHCP, and TCP `192.168.5.2:8000` (the mini's oMLX). Everything else is
  rejected — incl. DNS to Lima's resolver. Without the tunnel the VM has no internet (intended).
- **DNS:** eth0 gets no DNS (networkd drop-in `UseDNS=false`, no mDNS/LLMNR, no FallbackDNS).
  `awg-quick` sets the config's `DNS=` on `awg0` via resolved (exclusive `~.`).
- **VPN:** `ppa:amnezia/ppa` → `amneziawg` (DKMS kernel module) + `amneziawg-tools`,
  `awg-quick@awg0`, config `/etc/amnezia/amneziawg/awg0.conf` (600, root).
  If the Endpoint is a hostname, the host resolves it and pins the IP.
- **qBittorrent:** `qbittorrent-nox@<user>` (runs as the Lima user so it can write the
  virtiofs mount). Bound to interface `awg0` (second leak layer), saves to `/mnt/downloads`,
  Web UI on guest `127.0.0.1:8080`, Lima forwards only that to the mini's `127.0.0.1:8080`
  (not on the tailnet). Initial login: `~/vpnbox/qbittorrent-initial-login.txt` (600).
- **Autostart:** home-manager LaunchAgent `org.nix-community.home.vpnbox` runs
  `limactl start --foreground vpnbox` at login (guarded so it never auto-creates a default VM).
  Requires hridi's GUI session (auto-login) after a reboot.

## Files
- `vpnbox.yaml` – Lima instance definition
- `setup.sh` – host: create/start VM, provision (idempotent, safe to re-run)
- `guest/provision.sh` – guest: packages, AmneziaWG, DNS policy, kill switch, qBittorrent
- `guest/nftables.conf`, `guest/vpnbox-apply-config`, `guest/vpnbox-maintenance`
- `bin/vpnbox-load-config` – host: push `~/vpnbox/awg0.conf` into the guest and start the tunnel
- `.gitignore` – `*.conf` secrets / login files never go in git

## Day to day (on the mini, or `ssh mini` first)
```sh
scp awg0.conf mini:~/vpnbox/       # from the MacBook: AmneziaWG *native .conf* from the Amnezia app
vpnbox-load-config                 # install config, open endpoint rule, start awg0 (re-run after changing it)
vpn-shell                          # shell in the VM  (= limactl shell vpnbox)
vpn-shell curl -s https://ifconfig.me   # VPN public IP
vpnbox-maintenance on|off|status   # temporarily allow traffic outside the VPN (apt while VPN is down)
limactl list | limactl stop vpnbox | limactl start vpnbox
open http://127.0.0.1:8080         # qBittorrent (from the MacBook: ssh -L 8080:127.0.0.1:8080 mini)
```
Agents inside the VM can use the local LLM at `http://192.168.5.2:8000/v1`.

## Rebuild from scratch
```sh
limactl delete -f vpnbox
bash ~/.dotfiles/services/vpnbox/setup.sh
vpnbox-load-config
```
