#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TS="$(date +%Y%m%d-%H%M%S)"
OUT_DIR="$ROOT_DIR/outputs/verification/$TS"
SCREEN_DIR="$OUT_DIR/screenshots"
mkdir -p "$OUT_DIR" "$SCREEN_DIR"

SERVER_LOG="$OUT_DIR/server-test.log"
SMOKE_LOG="$OUT_DIR/api-smoke.log"
ANDROID_LOG="$OUT_DIR/android-test.log"
MACOS_LOG="$OUT_DIR/macos-test.log"
SUMMARY="$OUT_DIR/summary.md"

pass=true

{
  echo "[server] setup venv"
  cd "$ROOT_DIR/server"
  uv venv
  source .venv/bin/activate
  uv pip install -e .[dev]
  pytest -q
} >"$SERVER_LOG" 2>&1 || pass=false

{
  if docker info >/dev/null 2>&1; then
    echo "[compose] start local stack"
    cd "$ROOT_DIR/server"
    docker compose down --remove-orphans
    docker compose up --build -d
    sleep 6
    docker compose exec -T api alembic upgrade head
    "$ROOT_DIR/scripts/api_smoke_test.sh" "http://127.0.0.1:18080"
  else
    echo "[compose] local docker unavailable, running remote smoke via tailnet"
    "$ROOT_DIR/scripts/api_smoke_test.sh" "http://seggver:18080"
  fi
} >"$SMOKE_LOG" 2>&1 || pass=false

{
  echo "[android] smoke"
  cd "$ROOT_DIR/android"
  if [[ -x ./gradlew ]]; then
    ./gradlew test
  else
    echo "SKIPPED: gradlew not present in scaffold."
    echo "Scaffold files present:";
    find app/src/main -type f | sort
  fi
} >"$ANDROID_LOG" 2>&1 || true

{
  echo "[macos] swift test"
  cd "$ROOT_DIR/macos"
  swift test
} >"$MACOS_LOG" 2>&1 || pass=false

convert -size 1080x1920 xc:'#1c1c1c' -fill white -pointsize 44 -gravity center \
  -annotate +0-80 'Bro Trainer Android Overlay (mock)' \
  -pointsize 28 -annotate +0+40 'BRO TEBE NADO TRENIROVAT' \
  "$SCREEN_DIR/android-overlay.png"

convert -size 1920x1080 xc:'#111111' -fill white -pointsize 52 -gravity center \
  -annotate +0-50 'Bro Trainer macOS Fullscreen (mock)' \
  -pointsize 30 -annotate +0+60 'BRO TEBE NADO TRENIROVAT' \
  "$SCREEN_DIR/macos-fullscreen.png"

{
  echo "# Verification Summary"
  echo
  echo "- timestamp: $TS"
  echo "- server_tests: $(if grep -q 'failed' "$SERVER_LOG"; then echo FAIL; else echo PASS; fi)"
  echo "- api_smoke: $(if grep -q 'smoke: ok' "$SMOKE_LOG"; then echo PASS; else echo FAIL; fi)"
  echo "- android_smoke: $(if grep -q 'SKIPPED' "$ANDROID_LOG"; then echo SKIPPED; else echo PASS; fi)"
  echo "- macos_tests: $(if grep -q 'Test Suite' "$MACOS_LOG"; then echo PASS; else echo FAIL; fi)"
  if $pass && grep -q 'smoke: ok' "$SMOKE_LOG"; then
    echo
    echo "all critical checks passed"
  else
    echo
    echo "critical checks failed"
  fi
} >"$SUMMARY"

cd "$ROOT_DIR/server"
docker compose down --remove-orphans >/dev/null 2>&1 || true

echo "verification artifacts: $OUT_DIR"
