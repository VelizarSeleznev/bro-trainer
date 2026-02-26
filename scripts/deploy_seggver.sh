#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REMOTE="egg@seggver"
REMOTE_DIR="/home/egg/bro-trainer/server"

echo "[deploy] syncing server/ to ${REMOTE}:${REMOTE_DIR}"
ssh "$REMOTE" "mkdir -p '$REMOTE_DIR'"
if ssh "$REMOTE" "command -v rsync >/dev/null 2>&1"; then
  rsync -az --delete \
    --exclude '.venv' \
    --exclude '__pycache__' \
    --exclude '.pytest_cache' \
    "$ROOT_DIR/server/" "$REMOTE:$REMOTE_DIR/"
else
  COPYFILE_DISABLE=1 tar --exclude='.venv' --exclude='__pycache__' --exclude='.pytest_cache' --exclude='._*' -C "$ROOT_DIR" -cf - server \
    | ssh "$REMOTE" "find '$REMOTE_DIR' -mindepth 1 -delete && tar -xf - -C /home/egg/bro-trainer"
fi

echo "[deploy] docker compose up"
ssh "$REMOTE" "cd '$REMOTE_DIR' && docker compose down --remove-orphans && docker compose up --build -d"

echo "[deploy] running alembic migrations"
ssh "$REMOTE" "cd '$REMOTE_DIR' && docker compose exec -T api alembic upgrade head"

echo "[deploy] health check"
ssh "$REMOTE" "curl -fsS http://localhost:${BRO_TRAINER_API_PORT:-18080}/healthz"

echo "[deploy] done"
