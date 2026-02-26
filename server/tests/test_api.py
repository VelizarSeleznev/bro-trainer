from datetime import UTC, date, datetime, timedelta

from app.main import bus


async def test_healthz(client):
    response = await client.get("/healthz")
    assert response.status_code == 200
    assert response.json()["status"] == "ok"


async def test_activity_chunk_validation(client):
    started = datetime.now(UTC)
    ended = started - timedelta(minutes=1)
    response = await client.post(
        "/v1/activity/chunks",
        json={
            "device_id": "android-1",
            "started_at": started.isoformat(),
            "ended_at": ended.isoformat(),
            "app_id": "com.google.android.youtube",
            "category": "distracting",
        },
    )
    assert response.status_code == 400


async def test_daily_status_done_and_snooze(client):
    target_date = date.today().isoformat()

    get_response = await client.get("/v1/daily-status", params={"date": target_date})
    assert get_response.status_code == 200
    assert get_response.json()["date"] == target_date

    done_response = await client.post(
        "/v1/daily-status/done",
        json={"date": target_date, "source": "macos"},
    )
    assert done_response.status_code == 200
    assert done_response.json()["done_source"] == "macos"
    assert done_response.json()["workout_done_at"] is not None

    snooze_response = await client.post(
        "/v1/daily-status/snooze",
        json={"date": target_date, "source": "android", "minutes": 15},
    )
    assert snooze_response.status_code == 200
    assert snooze_response.json()["done_source"] == "android"
    assert snooze_response.json()["snoozed_until"] is not None


async def test_intervention_event(client):
    response = await client.post(
        "/v1/interventions/events",
        json={
            "device_id": "macos-1",
            "triggered_at": datetime.now(UTC).isoformat(),
            "reason": "threshold_reached",
            "action": "shown",
        },
    )
    assert response.status_code == 200
    assert response.json()["ok"] is True


async def test_broadcast_test_overlay(client, monkeypatch):
    captured: dict = {}

    async def fake_publish(payload: dict) -> None:
        captured.update(payload)

    monkeypatch.setattr(bus, "publish", fake_publish)

    response = await client.post(
        "/v1/interventions/broadcast-test",
        json={"device_id": "android-1", "platform": "android"},
    )

    assert response.status_code == 200
    body = response.json()
    assert body["ok"] is True
    assert body["trigger_id"]
    assert captured["type"] == "overlay_trigger"
    assert captured["initiated_by_device_id"] == "android-1"
    assert captured["initiated_by_platform"] == "android"
    assert captured["message"] == "BRO, TEBE NADO TRENIROVATSYA"


async def test_get_latest_broadcast_test_event(client):
    latest_before = await client.get("/v1/interventions/broadcast-test/latest")
    assert latest_before.status_code == 200
    assert latest_before.json()["event"] is None

    create = await client.post(
        "/v1/interventions/broadcast-test",
        json={"device_id": "macos-1", "platform": "macos"},
    )
    assert create.status_code == 200

    latest_after = await client.get("/v1/interventions/broadcast-test/latest")
    assert latest_after.status_code == 200
    event = latest_after.json()["event"]
    assert event["id"] > 0
    assert event["device_id"] == "macos-1"
