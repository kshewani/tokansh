#!/usr/bin/env bash
# Step 2: download DRUNIX (pinned version), build its tools and start the two-org test network.
# Safe to run again: a running network is left alone. RESET=1 deletes the network and its ledger.
set -euo pipefail
. "$(dirname "$0")/common.sh"
require_docker

step "Getting DRUNIX ($DRUNIX_COMMIT)"
if [ ! -d "$DRUNIX_DIR/.git" ]; then
  git clone https://github.com/npci/drunix.git "$DRUNIX_DIR"
fi
git -C "$DRUNIX_DIR" fetch -q origin
git -C "$DRUNIX_DIR" checkout -q "$DRUNIX_COMMIT"
ok "DRUNIX at $(git -C "$DRUNIX_DIR" log -1 --format='%h (%ad)' --date=short)"

step "Building DRUNIX tools (10-30 minutes the first time)"
(cd "$DRUNIX_DIR" && GOTOOLCHAIN=auto make peer orderer configtxgen configtxlator osnadmin cryptogen discover)
ok "Tools in $DRUNIX_DIR/build/bin"

if [ "${RESET:-0}" = "1" ]; then
  warn "RESET=1: removing the existing network and ALL its ledger data in 10 seconds (Ctrl+C to cancel)"
  sleep 10
  (cd "$TEST_NETWORK" && ./network.sh down)
fi

if container_running lp1.org1 && container_running orderer.example.com; then
  ok "The network is already running; leaving it as it is."
else
  step "Starting the network and creating channel 'mychannel' (downloads ~5 GB of images the first time)"
  (cd "$TEST_NETWORK" && ./network.sh up createChannel)
fi

step "Checking containers"
missing=0
for c in $CONTAINERS_STORAGE $CONTAINERS_CORE $CONTAINERS_PEERS; do
  if container_running "$c"; then ok "$c"; else warn "$c is NOT running"; missing=1; fi
done
[ "$missing" = 0 ] || die "Some containers are not running. Send the output above (and 'docker logs <name> --tail 30') for help."
[ -f "$SIGN_CERT" ] || die "Signing certificate not found at $SIGN_CERT"

step "Done"
echo "Next: ~/tokansh/deploy/gcp-drunix/3-deploy-chaincode.sh"
