#!/usr/bin/env bash
# Step 3: deploy the TokANSH chaincode (tokansh v1.3) on this network.
#
# The chaincode accepts property registrations from exactly one certificate (by fingerprint and
# name). Every new network creates a new User1 certificate, so this script copies the chaincode
# into $STATE_DIR and sets the fingerprint to this network's certificate. The repository copy is
# not changed.
#
# Redeploying an already deployed chaincode needs a higher sequence: CC_SEQUENCE=2 ./3-deploy-chaincode.sh
set -euo pipefail
. "$(dirname "$0")/common.sh"
require_docker
private_state_dir

CC_VERSION="${CC_VERSION:-1.3}"
CC_SEQUENCE="${CC_SEQUENCE:-1}"
CC_BUILD="$STATE_DIR/chaincode"
SOURCE="$TOKANSH_DIR/chaincode/tokansh/contract/contract.go"

step "Checking this network's signing certificate"
[ -f "$SIGN_CERT" ] || die "No certificate at $SIGN_CERT. Run 2-start-drunix.sh first."
FP=$(openssl x509 -in "$SIGN_CERT" -outform DER | sha256sum | cut -d' ' -f1)
subject=$(openssl x509 -in "$SIGN_CERT" -noout -subject -nameopt RFC2253 | sed 's/^subject=//')
issuer=$(openssl x509 -in "$SIGN_CERT" -noout -issuer -nameopt RFC2253 | sed 's/^issuer=//')
expected=$(grep -oE 'registrationDN[[:space:]]*=[[:space:]]*"[^"]+"' "$SOURCE" | sed -E 's/.*"(.*)"/\1/')
actual="x509::${subject}::${issuer}"
[ "$actual" = "$expected" ] || die "Certificate name does not match the chaincode.
  chaincode expects: $expected
  this network has:  $actual
Start the network without the '-ca' option (2-start-drunix.sh does), or ask for help."
ok "Name matches; fingerprint ${FP:0:12}…"

step "Preparing a copy of the chaincode for this network"
rm -rf "$CC_BUILD"
cp -r "$TOKANSH_DIR/chaincode/tokansh" "$CC_BUILD"
sed -i -E "s/(registrationFingerprint[[:space:]]*=[[:space:]]*\")[0-9a-f]{64}(\")/\1${FP}\2/" "$CC_BUILD/contract/contract.go"
grep -q "registrationFingerprint.*\"$FP\"" "$CC_BUILD/contract/contract.go" || die "Could not set the fingerprint in $CC_BUILD/contract/contract.go"
(cd "$CC_BUILD" && GOTOOLCHAIN=auto go mod vendor)
ok "Chaincode ready in $CC_BUILD"

step "Deploying chaincode 'tokansh' version $CC_VERSION, sequence $CC_SEQUENCE (5-10 minutes)"
log="$STATE_DIR/deploy-chaincode.log"
set +e
(cd "$TEST_NETWORK" && ./network.sh deployCC -ccn tokansh -ccp "$CC_BUILD" -ccl go \
  -ccv "$CC_VERSION" -ccs "$CC_SEQUENCE" -ccep "AND('Org1MSP.peer','Org2MSP.peer')") 2>&1 | tee "$log"
status=${PIPESTATUS[0]}
set -e
if [ "$status" -ne 0 ] || ! grep -q "Chaincode definition committed" "$log"; then
  if grep -qi "requested sequence is\|new definition must be sequence" "$log"; then
    die "Chaincode already deployed. To redeploy, run: CC_SEQUENCE=<next number> $0"
  fi
  die "Deployment failed. The full log is in $log (send its last 30 lines for help)."
fi
echo "$FP" > "$STATE_DIR/registration-fingerprint"
ok "Chaincode committed on channel mychannel"

step "Done"
echo "Next: ~/tokansh/deploy/gcp-drunix/4-setup-gateway.sh"
