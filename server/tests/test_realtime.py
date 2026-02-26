import pytest

from app.realtime import RealtimeBus


class FakePubSub:
    def __init__(self, messages: list[dict]):
        self._messages = messages

    async def subscribe(self, _channel: str) -> None:
        return None

    async def get_message(self, ignore_subscribe_messages: bool, timeout: float):
        _ = ignore_subscribe_messages
        _ = timeout
        if self._messages:
            return self._messages.pop(0)
        return None

    async def unsubscribe(self, _channel: str) -> None:
        return None

    async def close(self) -> None:
        return None


class FakeRedis:
    def __init__(self, pubsub: FakePubSub):
        self._pubsub = pubsub

    def pubsub(self) -> FakePubSub:
        return self._pubsub


@pytest.mark.asyncio
async def test_realtime_stream_emits_overlay_trigger_event(monkeypatch):
    payload = (
        '{"type":"overlay_trigger","trigger_id":"abc","message":"BRO, TEBE NADO TRENIROVATSYA",'
        '"initiated_by_device_id":"android-1","initiated_by_platform":"android",'
        '"created_at":"2026-02-26T10:00:00Z"}'
    )
    fake_pubsub = FakePubSub(messages=[{"data": payload}])
    bus = RealtimeBus()

    async def fake_get_redis():
        return FakeRedis(fake_pubsub)

    monkeypatch.setattr(bus, "_get_redis", fake_get_redis)
    stream = bus.stream()
    first = await anext(stream)
    await stream.aclose()

    assert first.startswith("event: overlay_trigger")
    assert "trigger_id" in first
