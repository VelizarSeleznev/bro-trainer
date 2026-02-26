import asyncio
import json
from collections.abc import AsyncGenerator

from redis.asyncio import Redis

from app.config import get_settings


class RealtimeBus:
    channel_name = "bro_trainer_daily_status"

    def __init__(self) -> None:
        self._redis: Redis | None = None

    async def _get_redis(self) -> Redis | None:
        settings = get_settings()
        if not settings.redis_url:
            return None
        if self._redis is None:
            self._redis = Redis.from_url(settings.redis_url)
        return self._redis

    async def publish(self, payload: dict) -> None:
        redis = await self._get_redis()
        if redis is None:
            return
        await redis.publish(self.channel_name, json.dumps(payload))

    async def stream(self) -> AsyncGenerator[str, None]:
        redis = await self._get_redis()
        if redis is None:
            while True:
                await asyncio.sleep(15)
                yield "event: heartbeat\ndata: {}\n\n"

        pubsub = redis.pubsub()
        await pubsub.subscribe(self.channel_name)
        try:
            while True:
                message = await pubsub.get_message(ignore_subscribe_messages=True, timeout=10.0)
                if message and message.get("data"):
                    payload = message["data"]
                    if isinstance(payload, bytes):
                        payload = payload.decode("utf-8")
                    event_name = "daily_status"
                    try:
                        payload_obj = json.loads(payload)
                        if payload_obj.get("type") == "overlay_trigger":
                            event_name = "overlay_trigger"
                    except (TypeError, json.JSONDecodeError):
                        event_name = "daily_status"
                    yield f"event: {event_name}\ndata: {payload}\n\n"
                else:
                    yield "event: heartbeat\ndata: {}\n\n"
                await asyncio.sleep(0)
        finally:
            await pubsub.unsubscribe(self.channel_name)
            await pubsub.close()


bus = RealtimeBus()
