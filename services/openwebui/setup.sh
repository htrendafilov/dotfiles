#!/usr/bin/env bash
# Generate secrets (once) and start Open WebUI + SearXNG.
set -euo pipefail
cd "$(dirname "$0")"
export PATH="${HOME}/.orbstack/bin:/opt/homebrew/bin:${PATH}"

if [[ ! -f .env ]]; then
  umask 077
  printf 'SEARXNG_SECRET=%s\nWEBUI_SECRET_KEY=%s\n' \
    "$(openssl rand -hex 32)" \
    "$(openssl rand -hex 32)" > .env
  echo "Wrote $(pwd)/.env (gitignored)."
fi

# Public URL on the tailnet (derived from this machine, kept out of git).
if ! grep -q "^WEBUI_URL=" .env; then
  dns=$(tailscale status --json | jq -r ".Self.DNSName" | sed "s/\\.$//")
  printf "WEBUI_URL=https://%s:8443\n" "$dns" >> .env
fi

if ! docker info >/dev/null 2>&1; then
  echo "OrbStack/Docker is not running. Opening OrbStack..."
  open -a OrbStack
  for i in $(seq 1 30); do
    docker info >/dev/null 2>&1 && break
    sleep 2
  done
  docker info >/dev/null 2>&1 || { echo "Docker did not become ready."; exit 1; }
fi

docker compose up -d
echo "Open WebUI: http://127.0.0.1:3000"
echo "Tailnet:    $(grep ^WEBUI_URL= .env | cut -d= -f2-)/"
