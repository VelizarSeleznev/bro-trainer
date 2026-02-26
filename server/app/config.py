from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    database_url: str = "sqlite+aiosqlite:///./bro_trainer.db"
    redis_url: str = ""
    app_host: str = "0.0.0.0"
    app_port: int = 8080
    auto_create_tables: bool = False

    default_threshold_minutes: int = 35
    default_cooldown_minutes: int = 20
    default_snooze_minutes: int = 15


@lru_cache
def get_settings() -> Settings:
    return Settings()
