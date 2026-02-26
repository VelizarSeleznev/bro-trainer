# Bro Trainer Server

## Quick start
```bash
cd server
uv venv
source .venv/bin/activate
uv pip install -e .[dev]
cp .env.example .env
export $(grep -v '^#' .env | xargs)
pytest
uvicorn app.main:app --reload --port 8080
```

## Migration
```bash
cd server
source .venv/bin/activate
alembic upgrade head
```
