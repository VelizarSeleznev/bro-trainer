# Runbook

## Local backend
1. `cd /Users/velizard/Projects/bro-trainer/server`
2. `uv venv`
3. `source .venv/bin/activate`
4. `uv pip install -e .[dev]`
5. `pytest`
6. `uvicorn app.main:app --reload --port 8080`

## Android local build + tests
1. `cd /Users/velizard/Projects/bro-trainer/android`
2. `./gradlew assembleDebug`
3. `./gradlew testDebugUnitTest`

## Full verification
- Run `cd /Users/velizard/Projects/bro-trainer && ./scripts/verify_all.sh`
- Artifacts are saved under `outputs/verification/<timestamp>/`.

## Deploy to seggver
- `cd /Users/velizard/Projects/bro-trainer`
- `./scripts/deploy_seggver.sh`
- Verify with `curl http://seggver:18080/healthz`

## Notes
- Android UI/overlay behavior validation requires a real device or emulator with Usage Access + Overlay permissions granted.
- Broadcast test overlay sync (phase 1) is online-only and requires connected SSE sessions.
- If `REDIS_URL` is empty, `/v1/interventions/broadcast-test` returns success but no cross-device delivery happens (heartbeat-only stream fallback).

## Manual cross-device broadcast validation
1. Start backend with Redis configured and reachable.
2. Run Android app and start monitoring service so SSE listener is active.
3. Run macOS app so SSE listener is active.
4. On Android press `Test Overlay`.
5. Verify overlay appears on Android (local fallback) and on macOS (SSE `overlay_trigger`).
6. Open macOS Settings and press `Broadcast Test Overlay`.
7. Verify overlay appears on macOS and Android.
