# DRUNIX Certificates Directory

Place your DRUNIX network certificates here. These are mounted to `/certs/` in the gateway container.

## Required Files

| File | Description | Source |
|------|-------------|--------|
| `User1@org1.example.com-cert.pem` | Org1 User1 signing certificate | `~/projects/drunix/drunix-network/test-network/organizations/peerOrganizations/org1.example.com/users/User1@org1.example.com/msp/signcerts/User1@org1.example.com-cert.pem` |
| `User1@org1.example.com-key` | Org1 User1 private key | `~/projects/drunix/drunix-network/test-network/organizations/peerOrganizations/org1.example.com/users/User1@org1.example.com/msp/keystore/*_sk` |
| `peer0.org1.example.com-tls-ca.crt` | Peer TLS CA certificate | `~/projects/drunix/drunix-network/test-network/organizations/peerOrganizations/org1.example.com/peers/peer0.org1.example.com/tls/ca.crt` |

## Current DRUNIX Containers

The running DRUNIX network uses these container names (mapped to host ports):

| Container | Host Port | Role |
|-----------|-----------|------|
| `lp1.org1` | 7051 | Lead Peer Org1 (gateway connects here) |
| `cp.org1` | 7061 | Committing Peer Org1 |
| `vs1.org1` | 7071 | VSCC Org1 |

Gateway configuration (in `gateway/.env`):
- `DRUNIX_PEER_ENDPOINT=dns:///host.docker.internal:7051` (lp1.org1)
- `DRUNIX_TLS_SERVER_NAME=peer0.org1.example.com` (must match the peer TLS certificate SAN)
- `DRUNIX_CHAINCODE=basic` (readonly diagnostics)
- `DRUNIX_CHANNEL=mychannel`
- `DRUNIX_MSP_ID=Org1MSP`

## Certificate Requirements

- **ECDSA P-256** keys
- **Currently valid** (not expired)
- **Certificate and key must match**
- Key file must be the raw private key (not the cert)

## Key Permissions (Docker)

The private key may stay at `0600`. The Compose stack does **not** mount the
key directory into the gateway as-is: the one-shot `gateway-key-init` service
copies `User1@org1.example.com-key` into the `gateway_secrets` volume, changes
its owner to the distroless `nonroot` user (`65532`), and sets mode `0400`.
The gateway then reads `/run/secrets/drunix_key` read-only.

After rotating the DRUNIX certificates and updating these files, refresh the
copy the gateway reads:

```bash
docker compose up -d --force-recreate gateway
# or explicitly:
docker compose run --rm gateway-key-init
docker compose restart gateway
```

Never commit the private key. It is a secret and must not be shared.

## Example Setup

```bash
# From DRUNIX test network directory
DRUNIX_NET=~/projects/drunix/drunix-network/test-network

# Copy certificates
cp "$DRUNIX_NET/organizations/peerOrganizations/org1.example.com/users/User1@org1.example.com/msp/signcerts/User1@org1.example.com-cert.pem" \
   ./drunix-certs/User1@org1.example.com-cert.pem

cp "$DRUNIX_NET/organizations/peerOrganizations/org1.example.com/users/User1@org1.example.com/msp/keystore/"*_sk \
   ./drunix-certs/User1@org1.example.com-key

cp "$DRUNIX_NET/organizations/peerOrganizations/org1.example.com/peers/peer0.org1.example.com/tls/ca.crt" \
   ./drunix-certs/peer0.org1.example.com-tls-ca.crt

# Verify key format
openssl ec -in ./drunix-certs/User1@org1.example.com-key -check -noout
```