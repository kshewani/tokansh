#!/usr/bin/env bash
# Health check for the VM: containers, services, gateway (local and public).
#   status.sh            check everything
#   status.sh --render   also print the values to paste into Render (includes the two secrets)
set -uo pipefail
. "$(dirname "$0")/common.sh"

step "DRUNIX containers"
for c in $CONTAINERS_STORAGE $CONTAINERS_CORE $CONTAINERS_PEERS; do
  if container_running "$c"; then ok "$c"; else warn "$c is not running (fix: sudo systemctl restart drunix-network tokansh-gateway)"; fi
done

step "Services"
for s in drunix-network tokansh-gateway caddy; do
  state=$(systemctl is-active "$s" 2>/dev/null || true)
  if [ "$state" = "active" ]; then ok "$s"; else warn "$s is ${state:-not installed}"; fi
done

step "Gateway"
local_reply=$(curl -s -m 5 "http://127.0.0.1:$GATEWAY_PORT/v1/tokansh/contract-info" || true)
if echo "$local_reply" | grep -q '"IssueANSH"'; then ok "Local gateway answers"; else warn "Local gateway: ${local_reply:-no answer} (see: sudo journalctl -u tokansh-gateway -n 30)"; fi
HOST=$(cat "$STATE_DIR/public-host" 2>/dev/null || true)
if [ -n "$HOST" ]; then
  if curl -s -m 8 "https://$HOST/v1/tokansh/contract-info" | grep -q '"IssueANSH"'; then ok "Public HTTPS: https://$HOST"; else warn "https://$HOST does not answer (see: sudo journalctl -u caddy -n 30)"; fi
else
  warn "No public address yet (run 5-setup-https.sh)"
fi

if [ "${1:-}" = "--render" ]; then
  [ -n "$HOST" ] || { warn "Run 5-setup-https.sh first."; exit 1; }
  step "Paste these into Render -> tokansh-api -> Environment (do NOT share them in chat or Git)"
  echo "DRUNIX_GATEWAY_URL=https://$HOST"
  echo "DRUNIX_GATEWAY_ALLOWED_HOSTS=$HOST"
  cat "$STATE_DIR/secrets.env"
fi
