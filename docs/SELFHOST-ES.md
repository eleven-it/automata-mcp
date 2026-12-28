# Automata MCP — auto-hospedaje en Oracle Cloud + Cloudflare

Fork **eleven-it/automata-mcp**: sin `mcp.getautomata.app`, sin imágenes del autor. Grok Bot (u otro cliente MCP) llama a `https://<tu-host>/mcp/<connection-id>` con `Authorization: Bearer wamcp_...`.

---

## Checklist manual (solo lo que tenés que hacer vos, en orden)

Tiempos orientativos en una tarde la primera vez; la VM y el túnel son los que más varían.

| Paso | Qué hacés | Tiempo aprox. |
|------|-----------|----------------|
| 1 | **Cuenta Oracle Cloud** → registrate en [cloud.oracle.com](https://cloud.oracle.com). Elegí **home region** (ej. São Paulo, Ashburn); no la cambiás fácil después. Verificación con tarjeta (puede haber retención ~1 USD). | 15–30 min |
| 2 | **API key OCI** → Perfil → Tokens/API keys → Generate → descargá la clave privada. Configurá `~/.oci/config` en tu PC **o** usá **Cloud Shell** en la consola (ya trae `oci`). | 10 min |
| 3 | **VM A1** → `deploy/oracle/terraform` (`terraform apply`) **o** `deploy/oracle/oci-create-instance.sh`. Si ves **Out of host capacity**, probá otro AD, otra hora u otro día (ver [README](../deploy/oracle/README.md)). | 10 min–varios días de reintentos |
| 4 | **SSH a la VM** → `ssh ubuntu@<ip-pública>`. Esperá que termine cloud-init (Docker listo): `cloud-init status --wait`. | 5–15 min |
| 5 | **Cuenta Cloudflare** → [dash.cloudflare.com](https://dash.cloudflare.com). **Add site** con tu dominio. | 5 min |
| 6 | **Nameservers** → En Namecheap/GoDaddy/etc. apuntá los NS que te da Cloudflare. Esperá propagación (minutos a 48 h). | 5 min + espera |
| 7 | **Túnel** → Zero Trust → Networks → Tunnels → Create → Cloudflared → copiá el **token**. Public hostname: `automata.tudominio.com` → `http://web:3000`. **No** pongas Cloudflare Access delante de `/mcp` (Grok usa Bearer). Opcional: Access solo para la UI `/`. | 10 min |
| 8 | **Telegram** → [my.telegram.org](https://my.telegram.org) → API development tools → anotá **api_id** y **api_hash**. | 5 min |
| 9 | **Instalar en la VM** → `git clone https://github.com/eleven-it/automata-mcp.git && cd automata-mcp && chmod +x deploy/*.sh && ./deploy/install.sh` (te pide hostname, token, Telegram). | 20–60 min (build arm64) |
| 10 | **Primer admin** → Abrí `https://automata.tudominio.com`, registrate (solo el **primer** usuario en DB vacía; después solo invitaciones). | 5 min |
| 11 | **Telegram** → Nueva conexión → emparejá con **código** en la app. | 5 min |
| 12 | **WhatsApp** → Preferible **número secundario**. Escaneá QR. Leé el aviso de ban (abajo). | 5 min |
| 13 | **Token MCP** → Alcance **solo lectura** primero, chats elegidos. Copiá `wamcp_...` una vez. | 5 min |
| 14 | **Grok Bot** → Conector MCP personalizado: URL `https://automata.tudominio.com/mcp/<connection-id>`, header `Authorization: Bearer wamcp_...`. | 5 min |

---

## Scripts del repo (los corrés en la VM salvo Terraform)

| Script | Uso |
|--------|-----|
| `deploy/oracle/terraform/` | VCN, SSH-only, A1.Flex, cloud-init (Docker, ufw, fail2ban, swap) |
| `deploy/oracle/oci-create-instance.sh` | Alternativa sin Terraform |
| `deploy/install.sh` | `.env`, build **linux/arm64**, compose up, health |
| `deploy/update.sh` | `git pull` + rebuild + restart |
| `deploy/backup.sh` | Postgres + volumen WhatsApp, cifrado GPG, rotación |
| `cloudflare/create-tunnel-route.sh` | Opcional (API token) |

Arquitectura: **no** abrís 80/443 en Oracle; solo SSH (restringilo a tu IP en Terraform `ssh_allowed_cidr`). El tráfico público entra por **Cloudflare Tunnel** (saliente desde la VM).

---

## my.telegram.org (detalle)

1. Entrá con tu cuenta Telegram.
2. API development tools → creá la app.
3. Guardá **api_id** (número) y **api_hash** (32 hex).
4. No uses credenciales de ejemplo del repo; el bridge **no** trae API compartida.

---

## WhatsApp — riesgo de ban

Cliente **no oficial** (Baileys / dispositivo vinculado). Meta puede limitar cuentas por spam o volumen.

- Usá un número **secundario** si podés.
- Token MCP **solo lectura** al principio.
- Respetá `WHATSAPP_SEND_PER_MINUTE=20` (subilo solo si hace falta).
- Nada de mensajes masivos a desconocidos.

Servidor: build desde `docker/whatsapp-server/Dockerfile` (código público pinneado `v3.6.15`), no GHCR del autor.

---

## Grok Bot — conector MCP

- **Nombre**: el que quieras (ej. `Automata WhatsApp+Telegram`).
- **URL**: `https://<hostname>/mcp/<connection-id>` (el id lo ves en el panel de la conexión).
- **Header**: `Authorization: Bearer <token>` (el token empieza con `wamcp_`).
- No pongas el token solo en la URL salvo que el cliente no soporte headers.

---

## Backups

```bash
echo 'frase-secreta-larga' > ~/.automata-backup-passphrase   # chmod 600
export BACKUP_PASSPHRASE="$(cat ~/.automata-backup-passphrase)"
./deploy/backup.sh
```

Guardá la frase **fuera** de la VM. Sin `TELEGRAM_SESSION_ENCRYPTION_KEY` / volumen Evolution perdés sesiones.

---

## Actualizaciones

```bash
./deploy/update.sh
```

`SELF_HOST_UPDATES_URL=off` por defecto — no hay call-home al autor.

---

## Infraestructura del autor desactivada en este fork

| Pieza | Estado |
|-------|--------|
| `NUXT_CLOUD_URL` / Stripe | No configurado en self-host |
| PostHog / `r.getautomata.app` | Solo si hosted + key |
| `billing.getautomata.app` updates | Default `off` |
| `ghcr.io/ju-li/*` | `docker-compose.selfhost.yml` build local |
| Registro abierto | `invite-only`; primer cuenta = admin |

---

## Solución de problemas

| Síntoma | Qué probar |
|---------|------------|
| **Out of host capacity** (Oracle A1) | Otro AD en tfvars, reintentar horas distintas, otra región solo al crear cuenta |
| Grok no conecta MCP | `NUXT_PUBLIC_APP_URL` = URL exacta del túnel; túnel apunta a `http://web:3000`; sin Access en `/mcp` |
| 502 en el dominio | `docker compose -f docker-compose.selfhost.yml ps`; `logs cloudflared`, `logs web` |
| Web unhealthy | `logs web`; primera subida tarda (migraciones). RAM: 12 GB recomendado con WhatsApp |
| Build arm64 falla en WhatsApp | `docker compose build evolution` de nuevo; red estable (clone + npm ci) |
| Telegram 503 | `TELEGRAM_API_ID` / `HASH` en `.env`; perfil `telegram` activo (`COMPOSE_PROFILES`) |
| Perdiste claves `.env` | Telegram re-emparejar; WhatsApp nuevo QR; mail cifrado irrecuperable sin `ENCRYPTION_MASTER_KEY` |

---

## WSL2 + Docker Desktop (alternativa)

Si no usás Oracle: igual podés usar `docker-compose.selfhost.yml` y `deploy/install.sh` en Ubuntu/WSL; el checklist de Cloudflare (pasos 5–7) y Telegram/Grok siguen igual. Oracle no es obligatorio si ya tenés otro host arm64/amd64.

Documentación upstream en inglés: `docs/self-hosting.md`, `docs/whatsapp.md`, `docs/telegram.md`.