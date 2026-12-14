#!/usr/bin/env bash
# Start the DRUNIX containers in the order that works after a VM restart.
# Run at boot by the drunix-network service (installed by 4-setup-gateway.sh); safe to run by hand.
set -euo pipefail
. "$(dirname "$0")/common.sh"

start_group() {  # name, seconds to wait afterwards, containers...
  local label=$1 wait=$2; shift 2
  echo "Starting $label: $*"
  docker start "$@" >/dev/null
  sleep "$wait"
}
for i in $(seq 1 30); do docker info >/dev/null 2>&1 && break; sleep 2; done
start_group "storage" 20 $CONTAINERS_STORAGE
start_group "orderer, validators and committing peers" 10 $CONTAINERS_CORE
start_group "lead peers" 15 $CONTAINERS_PEERS
echo "DRUNIX containers started."
