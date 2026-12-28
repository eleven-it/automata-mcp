#!/usr/bin/env bash
# Optional: create a remotely-managed Cloudflare tunnel and CNAME via API.
# Requires: curl, jq. Does NOT store secrets in the repo.
set -euo pipefail

: "${CF_ACCOUNT_ID:?set CF_ACCOUNT_ID}"
: "${CF_API_TOKEN:?set CF_API_TOKEN}"
: "${CF_ZONE_NAME:?set CF_ZONE_NAME e.g. ejemplo.com}"
: "${CF_HOSTNAME:?set CF_HOSTNAME e.g. automata.ejemplo.com}"
TUNNEL_NAME="${TUNNEL_NAME:-automata-mcp}"

api() {
  local method="$1" path="$2"
  shift 2
  curl -sS -X "$method" \
    -H "Authorization: Bearer $CF_API_TOKEN" \
    -H "Content-Type: application/json" \
    "https://api.cloudflare.com/client/v4$path" "$@"
}

ZONE_ID="$(api GET "/zones?name=$CF_ZONE_NAME" | jq -r '.result[0].id')"
if [[ -z "$ZONE_ID" || "$ZONE_ID" == "null" ]]; then
  echo "Zone not found: $CF_ZONE_NAME" >&2
  exit 1
fi

TUNNEL_JSON="$(api POST "/accounts/$CF_ACCOUNT_ID/cfd_tunnel" \
  -d "{\"name\":\"$TUNNEL_NAME\",\"tunnel_secret\":\"$(openssl rand -base64 32)\",\"config_src\":\"cloudflare\"}")"
if [[ "$(jq -r '.success' <<<"$TUNNEL_JSON")" != "true" ]]; then
  echo "$TUNNEL_JSON" >&2
  exit 1
fi

TUNNEL_ID="$(jq -r '.result.id' <<<"$TUNNEL_JSON")"
TOKEN="$(jq -r '.result.token' <<<"$TUNNEL_JSON")"

# Public hostname → origin is configured in Zero Trust UI for Docker service URL.
# Create DNS CNAME to the tunnel.
CNAME_TARGET="$TUNNEL_ID.cfargotunnel.com"
api POST "/zones/$ZONE_ID/dns_records" \
  -d "{\"type\":\"CNAME\",\"name\":\"${CF_HOSTNAME%%.*}\",\"content\":\"$CNAME_TARGET\",\"proxied\":true}" \
  | jq -r '.success, .errors'

echo ""
echo "Add to .env on the VM:"
echo "TUNNEL_TOKEN=$TOKEN"
echo ""
echo "In Zero Trust → Tunnel $TUNNEL_NAME → Public hostname:"
echo "  $CF_HOSTNAME → http://web:3000"
echo ""
echo "Do not enable Cloudflare Access on path /mcp — use Bearer token auth only."