from datetime import date, datetime
from typing import Literal

from pydantic import BaseModel, Field


class ActivityChunkIn(BaseModel):
    device_id: str
    started_at: datetime
    ended_at: datetime
    app_id: str
    category: str


class InterventionEventIn(BaseModel):
    device_id: str
    triggered_at: datetime
    reason: str
    action: str


class DailyStatusOut(BaseModel):
    date: date
    workout_done_at: datetime | None = None
    done_source: str | None = None
    snoozed_until: datetime | None = None


class DoneRequest(BaseModel):
    date: date
    source: str = Field(default="unknown")


class SnoozeRequest(BaseModel):
    date: date
    source: str = Field(default="unknown")
    minutes: int = Field(default=15, ge=1, le=240)


class AckResponse(BaseModel):
    ok: bool = True


class BroadcastTestRequest(BaseModel):
    device_id: str = Field(min_length=1, max_length=128)
    platform: Literal["android", "macos"]


class BroadcastTestAckResponse(AckResponse):
    trigger_id: str


class OverlayTriggerEvent(BaseModel):
    type: Literal["overlay_trigger"]
    trigger_id: str
    message: str
    initiated_by_device_id: str
    initiated_by_platform: Literal["android", "macos"]
    created_at: datetime


class BroadcastLatestEventOut(BaseModel):
    id: int
    device_id: str
    triggered_at: datetime


class BroadcastLatestResponse(BaseModel):
    event: BroadcastLatestEventOut | None = None
