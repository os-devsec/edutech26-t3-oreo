"""Configuración central de la API, leída desde variables de entorno / .env."""

from functools import lru_cache
from pathlib import Path

from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        # El .env vive en la raíz del repo, sin importar desde dónde se ejecute.
        env_file=Path(__file__).resolve().parents[2] / ".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    app_name: str = "Colegio 360 API"
    app_env: str = Field(default="development", description="development | staging | production")
    api_prefix: str = ""

    database_url: str = "postgresql://postgres:postgres@localhost:5432/colegio"
    db_pool_min: int = 1
    db_pool_max: int = 10

    # Token que usan n8n y servicios internos (Authorization: Bearer ...).
    internal_api_token: str = ""

    # Pasarela de pagos
    payment_provider: str = "mock"
    payment_webhook_secret: str = ""

    @property
    def is_development(self) -> bool:
        return self.app_env == "development"


@lru_cache
def get_settings() -> Settings:
    return Settings()
