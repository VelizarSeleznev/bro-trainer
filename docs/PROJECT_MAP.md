# Project Map

## Top-level
- `server/` backend API, DB models, migrations, tests, compose files.
- `android/` Gradle Android app (monitor service, overlay service, API client, unit tests).
- `macos/` Swift package for core rules/API client, SSE overlay sync support, plus app scaffolding docs/code.
- `docs/contracts/` source of truth for shared request/response shapes.
- `status/` independent progress trackers per platform agent.
- `scripts/` deploy and verification entrypoints.
- `outputs/verification/` generated verification artifacts.

## Ownership boundaries
- Server runtime and schema live only under `server/`.
- Android platform behavior lives only under `android/`.
- macOS platform behavior lives only under `macos/`.
- Shared contracts live only under `docs/contracts/`.

## Main entrypoints
- API server: `server/app/main.py`
- Android app: `android/app/src/main/java/com/brotrainer/ui/MainActivity.kt`
- Android realtime listener: `android/app/src/main/java/com/brotrainer/network/OverlaySyncClient.kt`
- macOS realtime listener: `macos/Sources/BroTrainerAppSupport/OverlaySyncService.swift`
- Deployment: `scripts/deploy_seggver.sh`
- Full verification: `scripts/verify_all.sh`
