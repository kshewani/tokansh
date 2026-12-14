# shellcheck shell=bash
# Shared settings for the GCP DRUNIX scripts. Sourced by the numbered scripts; not run directly.
# Nothing secret lives here. Secrets and keys stay in $STATE_DIR, outside the Git checkout.

SCRIPTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOKANSH_DIR="$(cd "$SCRIPTS_DIR/../.." && pwd)"

DRUNIX_DIR="${DRUNIX_DIR:-$HOME/drunix}"
# NPCI DRUNIX main at the time this setup was verified (npci/drunix 8090e0c, 17 Oct 2026).
DRUNIX_COMMIT="${DRUNIX_COMMIT:-8090e0ce58802c8a0f13d23a6abe5a2d35456cc5}"
TEST_NETWORK="$DRUNIX_DIR/drunix-network/test-network"
ORG1="$TEST_NETWORK/organizations/peerOrganizations/org1.example.com"
SIGN_CERT="$ORG1/users/User1@org1.example.com/msp/signcerts/User1@org1.example.com-cert.pem"
SIGN_KEY="$ORG1/users/User1@org1.example.com/msp/keystore/priv_sk"
PEER_TLS_CA="$ORG1/peers/peer0.org1.example.com/tls/ca.crt"

# Private folder for secrets, gateway settings and logs. Never inside the repository.
STATE_DIR="${STATE_DIR:-$HOME/tokansh-gateway}"
GATEWAY_PORT=8001

# Start order that works after a VM restart: storage first, then ordering/validation, then peers.
CONTAINERS_STORAGE="hlf_keydb_org1msp hlf_keydb_org2msp yugabyte-org1 yugabyte-org2"
CONTAINERS_CORE="orderer.example.com vs1.org1 vs1.org2 cp.org1 cp.org2"
CONTAINERS_PEERS="lp1.org1 lp1.org2"

if [ -t 1 ]; then B=$'\e[1m'; G=$'\e[32m'; Y=$'\e[33m'; R=$'\e[31m'; N=$'\e[0m'; else B=; G=; Y=; R=; N=; fi
step() { printf '\n%s==> %s%s\n' "$B" "$*" "$N"; }
ok()   { printf '%s✓ %s%s\n' "$G" "$*" "$N"; }
warn() { printf '%s! %s%s\n' "$Y" "$*" "$N"; }
die()  { printf '%s✗ %s%s\n' "$R" "$*" "$N" >&2; exit 1; }

require_docker() {
  docker info >/dev/null 2>&1 || die "Docker is not usable yet. Close this SSH window, open a new one, and run the script again."
}

container_running() { [ "$(docker inspect -f '{{.State.Running}}' "$1" 2>/dev/null)" = "true" ]; }

private_state_dir() { mkdir -p "$STATE_DIR"; chmod 700 "$STATE_DIR"; }
