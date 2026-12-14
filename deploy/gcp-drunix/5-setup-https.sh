#!/usr/bin/env bash
# Step 5: give the gateway a public HTTPS address with a free certificate (Caddy + sslip.io).
# The address is made from the VM's external IP: 35.200.12.34 -> https://35-200-12-34.sslip.io
# Needs ports 80 and 443 open (tick "Allow HTTP/HTTPS traffic" on the VM) and a static external IP.
# If Let's Encrypt refuses sslip.io, try: HOST_SUFFIX=nip.io ./5-setup-https.sh
set -euo pipefail
. "$(dirname "$0")/common.sh"
private_state_dir

step "Finding this VM's external IP"
IP=$(curl -s -m 5 -H "Metadata-Flavor: Google" \
  "http://169.254.169.254/computeMetadata/v1/instance/network-interfaces/0/access-configs/0/external-ip" || true)
[[ "$IP" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]] || IP=$(curl -s -m 5 https://api.ipify.org || true)
[[ "$IP" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "Could not find the external IP. Check the VM has an external IP address."
HOST="${IP//./-}.${HOST_SUFFIX:-sslip.io}"
ok "External IP $IP -> https://$HOST"

step "Checking the gateway runs locally"
curl -s -m 5 "http://127.0.0.1:$GATEWAY_PORT/v1/tokansh/contract-info" | grep -q '"IssueANSH"' \
  || die "The gateway is not answering on 127.0.0.1:$GATEWAY_PORT. Run 4-setup-gateway.sh first."
ok "Gateway OK"

step "Installing Caddy (HTTPS with an automatic Let's Encrypt certificate)"
command -v caddy >/dev/null 2>&1 || sudo DEBIAN_FRONTEND=noninteractive apt-get install -y caddy
sudo tee /etc/caddy/Caddyfile >/dev/null <<EOF
# TokANSH gateway: HTTPS in front of the gateway, which only listens on 127.0.0.1.
$HOST {
	reverse_proxy 127.0.0.1:$GATEWAY_PORT
}
EOF
sudo systemctl enable caddy >/dev/null
sudo systemctl restart caddy
echo "$HOST" > "$STATE_DIR/public-host"

step "Waiting for the certificate and the public address (up to 2 minutes)"
for i in $(seq 1 24); do
  if curl -s -m 8 "https://$HOST/v1/tokansh/contract-info" | grep -q '"IssueANSH"'; then
    ok "https://$HOST works"
    step "Done"
    echo "Next: ~/tokansh/deploy/gcp-drunix/status.sh --render   (prints the values to paste into Render)"
    exit 0
  fi
  sleep 5
done
echo "Caddy log:"; sudo journalctl -u caddy -n 25 --no-pager || true
die "https://$HOST is not reachable yet. Usual causes: ports 80/443 closed (tick 'Allow HTTP/HTTPS traffic' on the VM), or the certificate was refused (try HOST_SUFFIX=nip.io $0)."
