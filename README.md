# dotfiles

Declarative setup for my Macs: nix-darwin + home-manager + nix-homebrew.

## First run on a new Mac
1. `xcode-select --install`
2. Install Nix: `curl -fsSL https://install.determinate.systems/nix | sh -s -- install`
3. `git clone git@github.com:htrendafilov/dotfiles.git ~/dev/dotfiles && ln -sfn ~/dev/dotfiles ~/.dotfiles`
4. `sudo nix run nix-darwin/master#darwin-rebuild -- switch --flake ~/.dotfiles#HridisMini`

## After that
Edit files, then run `rebuild` (alias for `sudo darwin-rebuild switch --flake ~/.dotfiles`).
Roll back: `sudo darwin-rebuild --rollback`.

## Local LLM (oMLX + Pi)
- `darwin/common.nix`: tap `jundot/omlx`, brew `omlx` (`--with-grammar`, needed by Qwen4's tokenizer),
  LaunchDaemon `org.nixos.omlx` (runs as the user at boot, binds 127.0.0.1:8000).
- Model: `~/.omlx/models/Qwen4-35B-A3B-oQ4e-mtp` (from mlx-community/Qwen4-35B-A3B-oQ4e-mtp).
  Per-model settings (trust_remote_code, qwen4_ple_ssd_offload, mtp_enabled) live in `~/.omlx/model_settings.json` (runtime state, not in Nix).
- Chat UI: http://127.0.0.1:8000/admin/chat (set an admin API key on first visit to /admin).
- `home/default.nix`: nodejs_24, npm prefix `~/.npm-global`, `~/.pi/agent/models.json` (provider `omlx`).
  Install Pi once: `npm install -g --ignore-scripts @earendil-works/pi-coding-agent`; run `pi --provider omlx`.
- After `brew upgrade omlx` / reinstall, re-run the xgrammar rpath patch if `import xgrammar` fails.

## Open WebUI + SearXNG
- Compose stack: `services/openwebui/` (`./setup.sh` generates gitignored `.env` secrets, then starts the containers).
- Open WebUI is bound to `127.0.0.1:3000` and talks to oMLX at `http://host.docker.internal:8000/v1`. Ollama is disabled. Web search uses the `searxng` container (JSON output, no host port).
- On the tailnet: `https://<host>.<tailnet>.ts.net:8443/` (`tailscale serve --bg --https=8443 3000`). The existing serve of oMLX on port 443 is unchanged.
- First visit: create the first account — that user becomes the admin. Signup is left enabled for that.
- Startup: OrbStack is set to start at login and will bring back `restart: unless-stopped` containers. This is not a boot-time service. After a reboot, Open WebUI is only up once a user is logged in to a GUI session. macOS auto-login is not enabled.
- `~/.orbstack/bin` is on the PATH (docker, docker compose, orb).

Repo lives in `~/dev/dotfiles`; `~/.dotfiles` is a symlink to it and is the path used everywhere.

## Services
- `services/openwebui` – Open WebUI + SearXNG (OrbStack), tailnet `:8443`.
- `services/vpnbox` – Lima Linux VM whose only way out is AmneziaWG (kill switch, qBittorrent). See its README.
