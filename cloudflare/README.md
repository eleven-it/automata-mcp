# Cloudflare Tunnel (remotely managed)

## Recommended (dashboard)

1. Add your domain to Cloudflare (nameservers at Namecheap/GoDaddy → Cloudflare).
2. **Zero Trust** → **Networks** → **Tunnels** → **Create a tunnel** → **Cloudflared**.
3. Name it (e.g. `automata-oracle`), copy the **token** → `TUNNEL_TOKEN` in `.env`.
4. **Public Hostname**: `automata.tudominio.com` → Service **HTTP** → `http://web:3000` (Docker network; install script runs cloudflared in the same compose network).
5. Save. Do **not** put **Cloudflare Access** in front of `/mcp/*` — Grok sends `Authorization: Bearer` to MCP; Access would block the agent. Optional Access on the **web UI** only (path not `/mcp`).

## API helper (optional)

With a scoped API token (`Account.Cloudflare Tunnel:Edit`, `Zone.DNS:Edit`):

```bash
export CF_ACCOUNT_ID=...
export CF_API_TOKEN=...
export CF_ZONE_NAME=tudominio.com
export CF_HOSTNAME=automata.tudominio.com
./cloudflare/create-tunnel-route.sh
```

The script prints a **tunnel token** for `TUNNEL_TOKEN`; you still confirm the public hostname in the dashboard if the API route differs.

## TLS

Visitors (and Grok) hit `https://automata.tudominio.com`; TLS ends at Cloudflare. Set `NUXT_PUBLIC_APP_URL` to that exact URL.