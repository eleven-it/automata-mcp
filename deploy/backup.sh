#!/usr/bin/env bash
# Backup Postgres + WhatsApp session volume, encrypted, with rotation.
# Run on the VM from repo root (cron-friendly). Needs: docker compose, gpg, .env present.
set -euo pipefail

REPO_DIR="${REPO_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
COMPOSE_FILE="docker-compose.selfhost.yml"
BACKUP_DIR="${BACKUP_DIR:-$REPO_DIR/backups}"
KEEP="${KEEP:-7}"
STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
ARCHIVE="$BACKUP_DIR/automata-$STAMP.tar.gz"
ENCRYPTED="$ARCHIVE.gpg"

mkdir -p "$BACKUP_DIR"
cd "$REPO_DIR"

if [[ -z "${BACKUP_PASSPHRASE:-}" ]]; then
  if [[ -f "$REPO_DIR/.backup-passphrase" ]]; then
    BACKUP_PASSPHRASE="$(cat "$REPO_DIR/.backup-passphrase")"
  else
  echo "Set BACKUP_PASSPHRASE or create $REPO_DIR/.backup-passphrase (chmod 600)." >&2
  exit 1
  fi
fi

WORKDIR="$(mktemp -d)"
trap 'rm -rf "$WORKDIR"' EXIT

docker compose -f "$COMPOSE_FILE" exec -T postgres \
  pg_dump -U "${POSTGRES_USER:-automata}" "${POSTGRES_DB:-automata}" \
  | gzip > "$WORKDIR/postgres.sql.gz"

docker compose -f "$COMPOSE_FILE" --profile whatsapp run --rm --no-deps \
  -v evolution_instances:/data:ro \
  -v "$WORKDIR":/backup \
  alpine:3.21 tar -czf /backup/evolution_instances.tar.gz -C /data .

cp "$REPO_DIR/.env" "$WORKDIR/dotenv.redacted"
sed -i 's/=.*/=REDACTED/' "$WORKDIR/dotenv.redacted" 2>/dev/null || sed -i '' 's/=.*/=REDACTED/' "$WORKDIR/dotenv.redacted"

tar -czf "$ARCHIVE" -C "$WORKDIR" .

gpg --batch --yes --symmetric --cipher-algo AES256 \
  --passphrase "$BACKUP_PASSPHRASE" \
  -o "$ENCRYPTED" "$ARCHIVE"

rm -f "$ARCHIVE"

find "$BACKUP_DIR" -maxdepth 1 -name 'automata-*.tar.gz.gpg' -printf '%T@ %p\n' 2>/dev/null \
  | sort -rn | tail -n +"$((KEEP + 1))" | cut -d' ' -f2- | xargs -r rm -f

echo "Wrote $ENCRYPTED"
echo "Store BACKUP_PASSPHRASE offline; without it restores are impossible."