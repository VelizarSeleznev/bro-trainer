import os
from pathlib import Path

import pytest
from httpx import ASGITransport, AsyncClient

os.environ["DATABASE_URL"] = "sqlite+aiosqlite:///:memory:"
os.environ["REDIS_URL"] = ""
os.environ["AUTO_CREATE_TABLES"] = "true"

from app.config import get_settings
from app.db import get_engine, reset_db_caches
from app.models import Base

get_settings.cache_clear()
reset_db_caches()

from app.main import app


@pytest.fixture(autouse=True)
async def cleanup_db():
    async with get_engine().begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
    yield
    async with get_engine().begin() as conn:
        await conn.run_sync(Base.metadata.drop_all)


@pytest.fixture()
async def client() -> AsyncClient:
    transport = ASGITransport(app=app)
    async with AsyncClient(transport=transport, base_url="http://testserver") as ac:
        yield ac
