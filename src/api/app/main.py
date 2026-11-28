"""Punto de entrada de la API: `uvicorn app.main:app --reload` (desde src/api)."""

import logging
from contextlib import asynccontextmanager

from fastapi import FastAPI

from app.core.config import get_settings
from app.core.db import close_pool, init_pool
from app.core.errors import register_error_handlers
from app.modules import MODULES

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s: %(message)s")


@asynccontextmanager
async def lifespan(_: FastAPI):
    init_pool()
    yield
    close_pool()


def create_app() -> FastAPI:
    settings = get_settings()
    app = FastAPI(title=settings.app_name, version="0.1.0", lifespan=lifespan)
    register_error_handlers(app)

    for module in MODULES:
        for router in module.routers:
            app.include_router(router, prefix=settings.api_prefix)

    @app.get("/health", tags=["sistema"])
    def health() -> dict[str, str]:
        return {"estado": "ok"}

    return app


app = create_app()
