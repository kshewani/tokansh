# DRUNIX on a Google Cloud VM

Runs a two-org DRUNIX test network, the TokANSH chaincode and the TokANSH gateway on one VM, and
gives the gateway an HTTPS address for the Render backend. About 4-6 hours the first time, mostly
waiting for builds and downloads.

```
Vercel (UI) ──> Render (FastAPI, Neon PostgreSQL) ──HTTPS──> Caddy ──> TokANSH gateway (127.0.0.1:8001) ──> DRUNIX peers
                                                              └──────────── this VM ─────────────────────────────┘
```

Secrets, the network's keys and logs stay in `~/tokansh-gateway/` on the VM, outside the Git
checkout. Never copy them into Git or chat.

| Script | Does | Time |
|---|---|---|
| `1-install-tools.sh` | Git, Go, Docker, jq | 5 min |
| `2-start-drunix.sh` | DRUNIX (pinned to npci/drunix `8090e0c`), its tools, the network and channel `mychannel` | 30-60 min |
| `3-deploy-chaincode.sh` | TokANSH chaincode v1.3, with the registration fingerprint set to this network's certificate | 5-10 min |
| `4-setup-gateway.sh` | Gateway build, new secrets, start-on-boot services | 5 min |
| `5-setup-https.sh` | Public HTTPS address `https://<ip-with-dashes>.sslip.io` (Caddy, Let's Encrypt) | 5 min |
| `status.sh [--render]` | Health check; `--render` prints the values for Render | 1 min |

All scripts are safe to run again.

## 1. Create the VM (Google Cloud console)

1. console.cloud.google.com: start the **Free trial** with a Google account that has not used it before.
2. **Select project → New project** → `tokansh-drunix` → **Create**, then select it.
3. **Compute Engine → VM instances** (click **Enable** if asked) → **Create instance**:
   - Name `drunix`, region `asia-south1` (Mumbai)
   - Machine type **e2-standard-4** (4 vCPU, 16 GB)
   - Boot disk: **Ubuntu 24.04 LTS, x86/64**, **50 GB**, Balanced
   - Firewall: tick **Allow HTTP traffic** and **Allow HTTPS traffic**
4. **Create**, wait for the green tick.
5. Make the IP permanent: **VPC network → IP addresses** → the VM's external address → **⋯ → Promote to static IP address**.
6. Click **SSH** on the VM row. Run everything below in that window.

## 2. Get the code

```bash
git clone -b feature/db_schema https://github.com/kshewani/tokansh.git ~/tokansh
```

If the repository is private, Git asks for a username and password: use your GitHub username and a
Personal Access Token (GitHub → Settings → Developer settings → Personal access tokens), not your password.

## 3. Run the scripts

```bash
~/tokansh/deploy/gcp-drunix/1-install-tools.sh
```

Close the SSH window, open a new one (**SSH** again), then:

```bash
~/tokansh/deploy/gcp-drunix/2-start-drunix.sh
```
```bash
~/tokansh/deploy/gcp-drunix/3-deploy-chaincode.sh
```
```bash
~/tokansh/deploy/gcp-drunix/4-setup-gateway.sh
```
```bash
~/tokansh/deploy/gcp-drunix/5-setup-https.sh
```

Each script ends with **Done** and names the next one. If one stops with a red ✗, send its last
30 lines (never the secrets).

## 4. Connect Render (fresh database, because the ledger is new)

1. Neon (console.neon.tech) → your project → **Databases → New database** `tokansh_drunix2`.
   Copy its connection string (**Connect**, with that database selected).
2. On the VM:
   ```bash
   ~/tokansh/deploy/gcp-drunix/status.sh --render
   ```
3. Render → **tokansh-api → Environment → Edit**, set:
   - `DATABASE_URL` = the new Neon connection string
   - `DRUNIX_GATEWAY_URL`, `DRUNIX_GATEWAY_ALLOWED_HOSTS`, `TOKANSH_GATEWAY_SECRET`, `TOKANSH_OPERATOR_SECRET` = the values printed by `status.sh --render`
   - `SEED_SHOWCASE_ON_START` = `1`

   **Save, rebuild, and deploy.**
4. Render → **Logs**, search `SHOWCASE_SEED`, wait for `SHOWCASE_SEED: DONE`.
5. Delete the `SEED_SHOWCASE_ON_START` row and save.
6. `https://tokansh-api.onrender.com/api/v1/system/status`: **Go gateway** should be **CONNECTED**.

## 5. Daily use

- **Stop** when not testing (saves the trial credit): Compute Engine → VM instances → **⋯ → Stop**.
- **Start**: **⋯ → Start**. DRUNIX, the gateway and HTTPS start by themselves in about 2 minutes;
  ledger data is kept. Check with `~/tokansh/deploy/gcp-drunix/status.sh`.
- Credit left: **Billing → Overview**.

## Troubleshooting

| Problem | Fix |
|---|---|
| `Docker is not usable yet` | Close the SSH window, open a new one, run the script again |
| A container is not running | `sudo systemctl restart drunix-network tokansh-gateway`, then `status.sh` |
| `Chaincode already deployed` | `CC_SEQUENCE=2 ~/tokansh/deploy/gcp-drunix/3-deploy-chaincode.sh` (3 next time) |
| HTTPS not reachable | Check the VM has **Allow HTTP/HTTPS traffic** ticked; or `HOST_SUFFIX=nip.io ~/tokansh/deploy/gcp-drunix/5-setup-https.sh` and update Render's two gateway values |
| Gateway log | `sudo journalctl -u tokansh-gateway -n 50` |
| New secrets needed | `ROTATE=1 ~/tokansh/deploy/gcp-drunix/4-setup-gateway.sh`, then update both secrets in Render |
| Start over (deletes the ledger) | `RESET=1 ~/tokansh/deploy/gcp-drunix/2-start-drunix.sh`, then steps 3-5, a new Neon database and the showcase loader again |
