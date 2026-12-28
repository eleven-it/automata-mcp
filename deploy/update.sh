#!/usr/bin/env bash
# Pull latest fork main, rebuild images, restart stack (same profiles as install).
set -euo pipefail

REPO_DIR="${REPO_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
COMPOSE_FILE="docker-compose.selfhost.yml"
PROFILES="${COMPOSE_PROFILES:-whatsapp,telegram,tunnel}"
BRANCH="${BRANCH:-main}"

cd "$REPO_DIR"
export COMPOSE_PROFILES="$PROFILES"
export DOCKER_DEFAULT_PLATFORM="${DOCKER_DEFAULT_PLATFORM:-linux/arm64}"

git fetch origin "$BRANCH"
git checkout "$BRANCH"
git pull --ff-only origin "$BRANCH"

docker compose -f "$COMPOSE_FILE" build --pull
docker compose -f "$COMPOSE_FILE" up -d

echo "Waiting for web..."
for _ in $(seq 1 40); do
  if docker compose -f "$COMPOSE_FILE" exec -T web node -e \
    'fetch("http://127.0.0.1:3000/api/hosted").then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))' \
    2>/dev/null; then
    echo "Update complete."
    exit 0
  fi
  sleep 5
done

echo "Stack restarted; web health check timed out — inspect logs." >&2
exit 1