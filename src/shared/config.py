"""Configuración central de la API."""

from functools import lru_cache

from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=(".env", "../.env"),
        env_file_encoding="utf-8",
        extra="ignore",
        case_sensitive=False,
    )

    app_env: str = Field(default="development", alias="APP_ENV")
    app_name: str = Field(default="Colegio 360 API", alias="APP_NAME")
    database_url: str = Field(..., alias="DATABASE_URL")
    internal_api_token: str = Field(default="", alias="INTERNAL_API_TOKEN")
    cors_origins: str = Field(default="*", alias="CORS_ORIGINS")

    # Reportes PDF generados por n8n (botones "Generar reporte" del radar)
    n8n_report_webhook_url: str = Field(default="", alias="N8N_REPORT_WEBHOOK_URL")
    n8n_webhook_secret: str = Field(default="", alias="N8N_WEBHOOK_SECRET")
    n8n_report_timeout_seconds: float = Field(default=60, alias="N8N_REPORT_TIMEOUT_SECONDS")

    @property
    def cors_origin_list(self) -> list[str]:
        raw = self.cors_origins.strip()
        if raw == "*":
            return ["*"]
        return [origin.strip() for origin in raw.split(",") if origin.strip()]


@lru_cache
def get_settings() -> Settings:
    return Settings()
