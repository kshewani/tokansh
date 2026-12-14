#!/usr/bin/env bash
# Step 1: install Git, Go, Docker and helpers on a fresh Ubuntu 24.04 VM. Safe to run again.
set -euo pipefail
. "$(dirname "$0")/common.sh"

step "Checking the machine"
arch=$(uname -m)
[ "$arch" = "x86_64" ] || die "This setup needs an x86/64 VM (found $arch). Recreate the VM with an x86/64 Ubuntu image."
mem_gb=$(awk '/MemTotal/ {printf "%d", $2/1024/1024}' /proc/meminfo)
disk_gb=$(df -BG --output=avail "$HOME" | tail -1 | tr -dc '0-9')
ok "$(nproc) CPUs, ${mem_gb} GB RAM, ${disk_gb} GB free disk"
[ "$mem_gb" -ge 14 ] || warn "DRUNIX runs ~12 containers including two YugabyteDB databases; 16 GB (e2-standard-4) is recommended."
[ "$disk_gb" -ge 25 ] || warn "Less than 25 GB free disk; the DRUNIX images and build need about 20 GB."

step "Installing packages (Git, Go, build tools, jq, OpenSSL)"
sudo apt-get update -y
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y git jq make gcc build-essential ca-certificates curl golang-go openssl
ok "Go $(go version | awk '{print $3}') (GOTOOLCHAIN=auto later downloads the exact version DRUNIX asks for)"

step "Installing Docker"
if command -v docker >/dev/null 2>&1; then
  ok "Docker already installed: $(docker --version)"
else
  curl -fsSL https://get.docker.com | sudo sh
fi
sudo systemctl enable --now docker
sudo usermod -aG docker "$USER"
# DRUNIX's network.sh calls the old "docker-compose" command for YugabyteDB; map it to "docker compose".
if ! command -v docker-compose >/dev/null 2>&1; then
  printf '#!/bin/sh\nexec docker compose "$@"\n' | sudo tee /usr/local/bin/docker-compose >/dev/null
  sudo chmod +x /usr/local/bin/docker-compose
fi
ok "docker compose $(sudo docker compose version --short)"

step "Done"
echo "Next: CLOSE this SSH window and open a new one (so Docker works without sudo), then run:"
echo "  ~/tokansh/deploy/gcp-drunix/2-start-drunix.sh"
