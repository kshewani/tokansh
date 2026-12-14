#!/usr/bin/env bash
# Step 4: build the TokANSH gateway, create its secrets, and install two services so that starting
# the VM starts everything: drunix-network (containers in order) and tokansh-gateway.
#
# The gateway listens on 127.0.0.1 only; 5-setup-https.sh puts HTTPS in front of it.
# Secrets are created once in $STATE_DIR/secrets.env (never in Git). ROTATE=1 creates new ones.
set -euo pipefail
. "$(dirname "$0")/common.sh"
require_docker
private_state_dir

step "Building the gateway"
(cd "$TOKANSH_DIR/gateway" && GOTOOLCHAIN=auto go build -o bin/gateway ./cmd/gateway)
ok "$TOKANSH_DIR/gateway/bin/gateway"

step "Gateway secrets"
SECRETS="$STATE_DIR/secrets.env"
if [ -f "$SECRETS" ] && [ "${ROTATE:-0}" != "1" ]; then
  ok "Keeping the existing secrets in $SECRETS"
else
  umask 077
  { echo "TOKANSH_GATEWAY_SECRET=$(openssl rand -hex 32)"; echo "TOKANSH_OPERATOR_SECRET=$(openssl rand -hex 32)"; } > "$SECRETS"
  chmod 600 "$SECRETS"
  ok "New secrets written to $SECRETS (copy them into Render, never into Git or chat)"
fi

step "Gateway settings"
for f in "$SIGN_CERT" "$SIGN_KEY" "$PEER_TLS_CA"; do [ -f "$f" ] || die "Missing $f. Run steps 2 and 3 first."; done
cat > "$STATE_DIR/gateway.env" <<EOF
DRUNIX_MSP_ID=Org1MSP
DRUNIX_CERT_PATH=$SIGN_CERT
DRUNIX_KEY_PATH=$SIGN_KEY
DRUNIX_TLS_CA_PATH=$PEER_TLS_CA
DRUNIX_PEER_ENDPOINT=dns:///127.0.0.1:7051
DRUNIX_TLS_SERVER_NAME=peer0.org1.example.com
DRUNIX_LISTEN_ADDRESS=127.0.0.1:$GATEWAY_PORT
DRUNIX_EVALUATE_TIMEOUT=5s
EOF
chmod 600 "$STATE_DIR/gateway.env"
ok "$STATE_DIR/gateway.env"

step "Installing the start-up services"
chmod +x "$SCRIPTS_DIR"/*.sh
sudo tee /etc/systemd/system/drunix-network.service >/dev/null <<EOF
[Unit]
Description=DRUNIX test network containers (started in order)
After=docker.service network-online.target
Requires=docker.service
Wants=network-online.target

[Service]
Type=oneshot
RemainAfterExit=yes
User=$USER
ExecStart=$SCRIPTS_DIR/drunix-start-containers.sh

[Install]
WantedBy=multi-user.target
EOF
sudo tee /etc/systemd/system/tokansh-gateway.service >/dev/null <<EOF
[Unit]
Description=TokANSH DRUNIX gateway (127.0.0.1:$GATEWAY_PORT)
After=drunix-network.service
Requires=drunix-network.service

[Service]
User=$USER
EnvironmentFile=$STATE_DIR/secrets.env
EnvironmentFile=$STATE_DIR/gateway.env
ExecStart=$TOKANSH_DIR/gateway/bin/gateway
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF
sudo systemctl daemon-reload
sudo systemctl enable drunix-network.service tokansh-gateway.service >/dev/null
sudo systemctl start drunix-network.service
sudo systemctl restart tokansh-gateway.service
ok "Services installed; they start automatically whenever the VM starts"

step "Checking the gateway (up to 60 seconds)"
info=""
for i in $(seq 1 30); do
  info=$(curl -s -m 5 "http://127.0.0.1:$GATEWAY_PORT/v1/tokansh/contract-info" || true)
  echo "$info" | grep -q '"IssueANSH"' && break
  sleep 2
done
if echo "$info" | grep -q '"IssueANSH"'; then
  ok "Gateway answers and DRUNIX reports the tokansh contract: $(echo "$info" | jq -c '.data.functions' 2>/dev/null || echo "$info")"
else
  echo "Gateway reply: ${info:-<none>}"
  echo "Gateway log:"; sudo journalctl -u tokansh-gateway -n 20 --no-pager || true
  die "The gateway is not ready. Send the lines above for help."
fi

step "Done"
echo "Next: ~/tokansh/deploy/gcp-drunix/5-setup-https.sh"
