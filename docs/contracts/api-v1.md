# API v1 Contract

## ActivityChunk
```json
{
  "device_id": "android-pixel7",
  "started_at": "2026-02-25T20:00:00Z",
  "ended_at": "2026-02-25T20:35:00Z",
  "app_id": "com.google.android.youtube",
  "category": "distracting"
}
```

## DailyStatus
```json
{
  "date": "2026-02-25",
  "workout_done_at": "2026-02-25T20:40:00Z",
  "done_source": "macos",
  "snoozed_until": null
}
```

## Endpoints
- `GET /healthz`
- `POST /v1/activity/chunks`
- `POST /v1/interventions/events`
- `POST /v1/interventions/broadcast-test`
- `GET /v1/interventions/broadcast-test/latest`
- `GET /v1/daily-status?date=YYYY-MM-DD`
- `POST /v1/daily-status/done`
- `POST /v1/daily-status/snooze`
- `GET /v1/stream?device_id=...`

## BroadcastTestRequest
```json
{
  "device_id": "android-device-1",
  "platform": "android"
}
```

## BroadcastTestAckResponse
```json
{
  "ok": true,
  "trigger_id": "4f748389-5a4d-4d56-a746-07b0e8049538"
}
```

## BroadcastLatestResponse
```json
{
  "event": {
    "id": 27,
    "device_id": "android-device-1",
    "triggered_at": "2026-02-26T12:08:15.218540Z"
  }
}
```

If no events exist yet:
```json
{
  "event": null
}
```

## SSE events
- `daily_status`: existing done/snooze state updates.
- `overlay_trigger`: cross-device test overlay command.

`overlay_trigger` payload:
```json
{
  "type": "overlay_trigger",
  "trigger_id": "4f748389-5a4d-4d56-a746-07b0e8049538",
  "message": "BRO, TEBE NADO TRENIROVATSYA",
  "initiated_by_device_id": "android-device-1",
  "initiated_by_platform": "android",
  "created_at": "2026-02-26T08:15:22.135216Z"
}
```
