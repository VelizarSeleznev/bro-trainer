#!/usr/bin/env bash
set -euo pipefail

BASE_URL="${1:-http://127.0.0.1:18080}"
TODAY="$(date +%F)"
NOW="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
STARTED="$(date -u -v-35M +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || python3 - <<'PY'
from datetime import datetime, timedelta, timezone
print((datetime.now(timezone.utc)-timedelta(minutes=35)).strftime('%Y-%m-%dT%H:%M:%SZ'))
PY
)"

curl -fsS "$BASE_URL/healthz" >/dev/null

curl -fsS -X POST "$BASE_URL/v1/activity/chunks" \
  -H 'Content-Type: application/json' \
  -d "{\"device_id\":\"android-demo\",\"started_at\":\"$STARTED\",\"ended_at\":\"$NOW\",\"app_id\":\"com.google.android.youtube\",\"category\":\"distracting\"}" >/dev/null

curl -fsS -X POST "$BASE_URL/v1/interventions/events" \
  -H 'Content-Type: application/json' \
  -d "{\"device_id\":\"android-demo\",\"triggered_at\":\"$NOW\",\"reason\":\"threshold_reached\",\"action\":\"shown\"}" >/dev/null

curl -fsS -X POST "$BASE_URL/v1/daily-status/snooze" \
  -H 'Content-Type: application/json' \
  -d "{\"date\":\"$TODAY\",\"source\":\"android\",\"minutes\":15}" >/dev/null

curl -fsS -X POST "$BASE_URL/v1/daily-status/done" \
  -H 'Content-Type: application/json' \
  -d "{\"date\":\"$TODAY\",\"source\":\"macos\"}" >/dev/null

OUT="$(curl -fsS "$BASE_URL/v1/daily-status?date=$TODAY")"
echo "$OUT" | grep -q '"done_source":"macos"'

STREAM_SNIPPET="$(curl -sN --max-time 3 "$BASE_URL/v1/stream?device_id=smoke" | head -n 4 || true)"
echo "$STREAM_SNIPPET" | grep -q 'event: hello'

echo "smoke: ok"
