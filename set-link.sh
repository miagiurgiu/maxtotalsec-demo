#!/usr/bin/env bash
# Point the fixed QR code at the current tunnel.
#   ./set-link.sh        use the running tunnel (start it first with MaxTotalSec/start-tunnel.sh)
#   ./set-link.sh off    show "not live" instead
set -euo pipefail
cd "$(dirname "$0")"
PAGE="https://miagiurgiu.github.io/maxtotalsec-demo"

# Only ever commit to this folder's own repository, never to one in a parent folder.
if [ ! -d .git ] || ! git remote get-url origin >/dev/null 2>&1; then
  echo "This folder is not published to GitHub yet, so there is no page to update."; exit 1
fi

if [ "${1:-}" = off ]; then
  LINK=offline
else
  if [ "$(docker inspect -f '{{.State.Running}}' mts-tunnel 2>/dev/null || true)" != true ]; then
    echo "The tunnel is not running. Start it first: ./start-tunnel.sh in MaxTotalSec"; exit 1
  fi
  LINK="$(docker logs mts-tunnel 2>&1 | grep -o 'https://[a-z0-9-]*\.trycloudflare\.com' | tail -1 || true)"
  [ -n "$LINK" ] || { echo "No tunnel link found yet. Try again in a few seconds."; exit 1; }
fi

echo "$LINK" > link.txt
git add link.txt
git diff --cached --quiet || git commit -qm "Update demo link"
git -c credential.helper= -c credential.helper='!gh auth git-credential' push -q origin main

echo "Waiting for the page to update (usually about a minute)..."
for _ in $(seq 1 60); do
  if [ "$(curl -sf "$PAGE/link.txt?t=$(date +%s)" || true)" = "$LINK" ]; then
    echo "Done. $PAGE/ now points to: $LINK"; exit 0
  fi
  sleep 5
done
echo "Not updated after 5 minutes. Check: https://github.com/miagiurgiu/maxtotalsec-demo/actions"; exit 1
