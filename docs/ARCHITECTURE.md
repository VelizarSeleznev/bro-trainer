# Architecture

## Invariants
1. All device-side decisioning is local-first.
2. Server syncs only state/events and does not inspect user content.
3. Tracked activity stores metadata only (`app_id`, timestamps, category).
4. Daily state (`done`, `snooze`) is globally shared and streamed via SSE.
5. MVP trust model: private tailnet access (no standalone auth layer).
6. Test overlay broadcast uses SSE realtime fanout to all connected clients.

## Components
- API: FastAPI service exposing v1 endpoints.
- DB: Postgres for persistent entities.
- Redis: transient pub/sub bus for realtime SSE fanout.
- Clients: Android and macOS process local rules and push events.

## Data flow
1. Client sends activity chunks and intervention actions.
2. Client marks `done`/`snooze` through API.
3. API stores state in Postgres and publishes event to Redis channel.
4. SSE streams forward updates to all connected devices.
5. Broadcast test trigger endpoint publishes `overlay_trigger` commands for cross-device popup testing.
