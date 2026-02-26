from datetime import UTC, date, datetime, timedelta
from uuid import uuid4

from fastapi import Depends, FastAPI, HTTPException, Query
from fastapi.responses import StreamingResponse
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.config import get_settings
from app.db import get_db, get_engine
from app.models import ActivityChunk, Base, DailyStatus, InterventionEvent
from app.realtime import bus
from app.schemas import (
    AckResponse,
    ActivityChunkIn,
    BroadcastTestAckResponse,
    BroadcastLatestEventOut,
    BroadcastLatestResponse,
    BroadcastTestRequest,
    DailyStatusOut,
    DoneRequest,
    InterventionEventIn,
    OverlayTriggerEvent,
    SnoozeRequest,
)

app = FastAPI(title="Bro Trainer API", version="0.1.0")


@app.on_event("startup")
async def startup() -> None:
    settings = get_settings()
    if settings.auto_create_tables:
        async with get_engine().begin() as conn:
            await conn.run_sync(Base.metadata.create_all)


@app.get("/healthz")
async def healthz() -> dict[str, str]:
    return {"status": "ok"}


async def _get_or_create_daily_status(session: AsyncSession, target_date: date) -> DailyStatus:
    result = await session.execute(select(DailyStatus).where(DailyStatus.date == target_date))
    status = result.scalar_one_or_none()
    if status:
        return status

    status = DailyStatus(date=target_date)
    session.add(status)
    await session.flush()
    return status


@app.post("/v1/activity/chunks", response_model=AckResponse)
async def create_activity_chunk(payload: ActivityChunkIn, session: AsyncSession = Depends(get_db)) -> AckResponse:
    if payload.ended_at <= payload.started_at:
        raise HTTPException(status_code=400, detail="ended_at must be greater than started_at")

    chunk = ActivityChunk(**payload.model_dump())
    session.add(chunk)
    await session.commit()
    return AckResponse()


@app.post("/v1/interventions/events", response_model=AckResponse)
async def create_intervention_event(
    payload: InterventionEventIn, session: AsyncSession = Depends(get_db)
) -> AckResponse:
    event = InterventionEvent(**payload.model_dump())
    session.add(event)
    await session.commit()
    return AckResponse()


@app.post("/v1/interventions/broadcast-test", response_model=BroadcastTestAckResponse)
async def broadcast_test_overlay(
    payload: BroadcastTestRequest, session: AsyncSession = Depends(get_db)
) -> BroadcastTestAckResponse:
    now = datetime.now(UTC)
    trigger_id = str(uuid4())
    event = OverlayTriggerEvent(
        type="overlay_trigger",
        trigger_id=trigger_id,
        message="BRO, TEBE NADO TRENIROVATSYA",
        initiated_by_device_id=payload.device_id,
        initiated_by_platform=payload.platform,
        created_at=now,
    )

    # Store trigger actions for minimal server-side auditability.
    session.add(
        InterventionEvent(
            device_id=payload.device_id,
            triggered_at=now,
            reason="broadcast_test",
            action="triggered",
        )
    )
    await session.commit()
    await bus.publish(event.model_dump(mode="json"))
    return BroadcastTestAckResponse(ok=True, trigger_id=trigger_id)


@app.get("/v1/interventions/broadcast-test/latest", response_model=BroadcastLatestResponse)
async def get_latest_broadcast_test_event(session: AsyncSession = Depends(get_db)) -> BroadcastLatestResponse:
    result = await session.execute(
        select(InterventionEvent)
        .where(
            InterventionEvent.reason == "broadcast_test",
            InterventionEvent.action == "triggered",
        )
        .order_by(InterventionEvent.id.desc())
        .limit(1)
    )
    event = result.scalar_one_or_none()
    if event is None:
        return BroadcastLatestResponse(event=None)
    return BroadcastLatestResponse(
        event=BroadcastLatestEventOut(id=event.id, device_id=event.device_id, triggered_at=event.triggered_at)
    )


@app.get("/v1/daily-status", response_model=DailyStatusOut)
async def get_daily_status(
    target_date: date = Query(..., alias="date"), session: AsyncSession = Depends(get_db)
) -> DailyStatusOut:
    status = await _get_or_create_daily_status(session, target_date)
    await session.commit()
    return DailyStatusOut.model_validate(status, from_attributes=True)


@app.post("/v1/daily-status/done", response_model=DailyStatusOut)
async def mark_done(payload: DoneRequest, session: AsyncSession = Depends(get_db)) -> DailyStatusOut:
    status = await _get_or_create_daily_status(session, payload.date)
    status.workout_done_at = datetime.now(UTC)
    status.done_source = payload.source
    status.snoozed_until = None
    await session.commit()

    response = DailyStatusOut.model_validate(status, from_attributes=True)
    await bus.publish({"type": "done", **response.model_dump(mode="json")})
    return response


@app.post("/v1/daily-status/snooze", response_model=DailyStatusOut)
async def mark_snooze(payload: SnoozeRequest, session: AsyncSession = Depends(get_db)) -> DailyStatusOut:
    status = await _get_or_create_daily_status(session, payload.date)
    status.done_source = payload.source
    status.snoozed_until = datetime.now(UTC) + timedelta(minutes=payload.minutes)
    await session.commit()

    response = DailyStatusOut.model_validate(status, from_attributes=True)
    await bus.publish({"type": "snooze", **response.model_dump(mode="json")})
    return response


@app.get("/v1/stream")
async def stream_status(device_id: str = Query(...)) -> StreamingResponse:
    async def event_stream():
        yield f"event: hello\ndata: {{\"device_id\": \"{device_id}\"}}\n\n"
        async for message in bus.stream():
            yield message

    return StreamingResponse(event_stream(), media_type="text/event-stream")
